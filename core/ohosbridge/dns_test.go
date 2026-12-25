package main

import (
	"context"
	"encoding/json"
	"fmt"
	D "github.com/miekg/dns"
	"net"
	"reflect"
	"testing"
	"time"

	"github.com/metacubex/mihomo/config"
	C "github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/dns"
)

func TestProfileDNSDetection(t *testing.T) {
	for src, want := range map[string]bool{
		"proxies: []": false, "# dns: {enable: true}": false, "dns: {}": false,
		"dns: {enable: false}": true, "dns:\n  nameserver: [1.1.1.1]": true,
		"base: &settings {enable: true}\ndns: *settings": true,
	} {
		got, err := profileHasDNS([]byte(src))
		if err != nil || got != want {
			t.Fatalf("dns check %q: %v %v", src, got, err)
		}
	}
}

func TestDNSPreset(t *testing.T) {
	raw, err := config.UnmarshalRawConfig([]byte(`dns:
  enable: true
  enhanced-mode: fake-ip
  nameserver: [192.0.2.1]
  proxy-server-nameserver: [192.0.2.2]
  proxy-server-nameserver-policy: {"+.example.test": 192.0.2.3}
  nameserver-policy: {"+.example.test": 192.0.2.4}
  fallback: [192.0.2.5]
  direct-nameserver: [192.0.2.6]
  respect-rules: true
`))
	if err != nil {
		t.Fatal(err)
	}
	d := raw.DNS
	dnsOverrides{}.applyDNS(&d, []string{"192.0.2.8"})
	if !reflect.DeepEqual(raw.DNS, d) {
		t.Fatal("disabled options modified profile")
	}
	var ov struct{ dnsOverrides }
	if err := json.Unmarshal([]byte(`{"oneClickDns":true}`), &ov); err != nil {
		t.Fatal(err)
	}
	ov.applyDNS(&d, nil)
	if d.RespectRules || d.NameServerPolicy != raw.DNS.NameServerPolicy || d.ProxyServerNameserverPolicy != raw.DNS.ProxyServerNameserverPolicy || len(d.DirectNameServer)+len(d.Fallback) != 0 || d.EnhancedMode != raw.DNS.EnhancedMode {
		t.Fatal("preset policy")
	}
	if len(d.NameServer) != 2 || !reflect.DeepEqual(d.ProxyServerNameserver, raw.DNS.ProxyServerNameserver) {
		t.Fatal("preset overwrote explicit node resolver")
	}
	if _, err = dns.ParseNameServer(d.ProxyServerNameserver); err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal([]byte(`{"oneClickDns":true,"dnsProxyNameserver":"192.0.2.7, 192.0.2.8","dnsNameserver":"192.0.2.9","appendSystemDns":true}`), &ov); err != nil {
		t.Fatal(err)
	}
	ov.applyDNS(&d, []string{"192.0.2.9", "::ffff:192.0.2.9", "192.168.1.1", "192.168.1.1", "172.19.0.2", "fdfe:dcba:9876::2", "::1", "127.0.0.1", "::", "invalid", "2001:db8::1"})
	if !reflect.DeepEqual(d.NameServer, []string{"192.0.2.9", "192.168.1.1", "2001:db8::1"}) || !reflect.DeepEqual(d.ProxyServerNameserver, []string{"192.0.2.7", "192.0.2.8"}) {
		t.Fatal("manual DNS and physical DNS precedence", d.NameServer, d.ProxyServerNameserver)
	}
	if _, err = dns.ParseNameServer(d.NameServer); err != nil {
		t.Fatal(err)
	}
	d = raw.DNS
	dnsOverrides{ProxyNameserver: "192.0.2.7"}.applyDNS(&d, nil)
	if d.ProxyServerNameserverPolicy != nil || d.NameServerPolicy == nil || len(d.Fallback) != 1 || d.ProxyServerNameserver[0] != "192.0.2.7" {
		t.Fatal("node-only override")
	}
}

// Use a local resolver and a separate, unreachable default so that the
// assertion checks actual wildcard routing, not just the configuration fields.
func TestPresetNodeDomainRouting(t *testing.T) {
	conn, err := net.ListenPacket("udp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	server := &D.Server{PacketConn: conn, Handler: D.HandlerFunc(func(w D.ResponseWriter, req *D.Msg) {
		reply := new(D.Msg)
		reply.SetReply(req)
		if len(req.Question) > 0 && req.Question[0].Name == "edge.nodes.test." {
			reply.Answer = []D.RR{&D.A{Hdr: D.RR_Header{Name: req.Question[0].Name, Rrtype: D.TypeA, Class: D.ClassINET, Ttl: 15}, A: net.IPv4(192, 0, 2, 34)}}
		}
		_ = w.WriteMsg(reply)
	})}
	go server.ActivateAndServe()
	defer server.Shutdown()
	for _, enabled := range []bool{false, true} {
		raw, err := config.UnmarshalRawConfig([]byte(fmt.Sprintf(`dns:
  enable: true
  default-nameserver: [192.0.2.9]
  nameserver: ["127.0.0.1:1"]
  nameserver-policy:
    "*.nodes.test": ["%s"]
`, conn.LocalAddr())))
		if err != nil {
			t.Fatal(err)
		}
		dnsOverrides{OneClickDNS: enabled}.applyDNS(&raw.DNS, nil)
		if raw.DNS.DefaultNameserver[0] != "192.0.2.9" {
			t.Fatal("lost profile bootstrap")
		}
		if enabled {
			if len(raw.DNS.ProxyServerNameserver) != 3 || raw.DNS.ProxyServerNameserverPolicy == nil {
				t.Fatal("missing preset or node policy")
			}
			raw.DNS.ProxyServerNameserver = []string{"127.0.0.1:1"}
		}
		cfg, err := config.ParseRawConfig(raw)
		if err != nil {
			t.Fatal(err)
		}
		d := cfg.DNS
		r := dns.NewResolver(dns.Config{Main: d.NameServer, Default: d.DefaultNameserver, Policy: d.NameServerPolicy,
			ProxyServer: d.ProxyServerNameserver, ProxyServerPolicy: d.ProxyServerPolicy})
		nodeResolver := r.Resolver
		if enabled {
			nodeResolver = r.ProxyResolver
		}
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		ips, err := nodeResolver.LookupIPv4(ctx, "edge.nodes.test")
		cancel()
		if err != nil || len(ips) != 1 || ips[0].String() != "192.0.2.34" {
			t.Fatalf("preset=%v: %v %v", enabled, ips, err)
		}
	}
}

type fallbackOnlyDomain struct{}

func (fallbackOnlyDomain) MatchDomain(name string) bool { return name == "fallback.test" }

func TestAutoNodeDNS(t *testing.T) {
	raw := config.RawDNS{FallbackFilter: config.RawFallbackFilter{GeoIP: true}}
	secure := dns.NameServer{Net: "https", Addr: "https://primary.test/dns-query"}
	backup := dns.NameServer{Net: "tls", Addr: "192.0.2.5:853"}
	plain := dns.NameServer{Addr: "192.0.2.1:53"}
	profile := config.DNS{
		Enable: true, NameServer: []dns.NameServer{secure, plain},
		Fallback:             []dns.NameServer{backup},
		NameServerPolicy:     []dns.Policy{{Domain: "policy.test", NameServers: []dns.NameServer{plain}}},
		FallbackDomainFilter: []C.DomainMatcher{fallbackOnlyDomain{}},
	}
	d := profile
	autoNodeDNS(&d, raw)
	if !reflect.DeepEqual(d.ProxyServerNameserver, []dns.NameServer{secure}) ||
		len(d.ProxyServerPolicy) != 2 || !reflect.DeepEqual(d.ProxyServerPolicy[0], profile.NameServerPolicy[0]) ||
		!d.ProxyServerPolicy[1].Matcher.MatchDomain("fallback.test") || !reflect.DeepEqual(d.ProxyServerPolicy[1].NameServers, profile.Fallback) {
		t.Fatal("node DNS or policy precedence")
	}
	d.ProxyServerNameserver = nil
	d.ProxyServerPolicy = nil
	if !reflect.DeepEqual(profile, d) {
		t.Fatal("changed regular DNS")
	}
	for _, mode := range []string{"explicit", "plain", "no-fallback", "no-geoip", "routed", "disabled", "respect-rules", "policy"} {
		d = profile
		r := raw
		switch mode {
		case "explicit":
			d.ProxyServerNameserver = []dns.NameServer{backup}
		case "plain":
			d.NameServer = []dns.NameServer{plain}
		case "no-fallback":
			d.Fallback = nil
		case "no-geoip":
			r.FallbackFilter.GeoIP = false
		case "routed":
			routed := secure
			routed.ProxyName = "test"
			d.NameServer = []dns.NameServer{routed}
		case "disabled":
			d.Enable = false
		case "respect-rules":
			r.RespectRules = true
		case "policy":
			d.ProxyServerPolicy = d.NameServerPolicy
		}
		before := d
		autoNodeDNS(&d, r)
		if !reflect.DeepEqual(d, before) {
			t.Fatal(mode)
		}
	}
}
