package main

/*
#include <stdint.h>
#include <stdlib.h>
#include "bridge.h"
*/
import "C"

import (
	"encoding/json"
	"fmt"
	"net"
	"net/netip"
	"os"
	"runtime"
	"strings"
	"sync"
	"syscall"
	"time"
	"unsafe"

	"github.com/metacubex/chi"
	"github.com/metacubex/chi/render"
	"github.com/metacubex/http"

	"github.com/metacubex/mihomo/component/dialer"
	"github.com/metacubex/mihomo/component/geodata"
	"github.com/metacubex/mihomo/component/iface"
	"github.com/metacubex/mihomo/component/process"
	"github.com/metacubex/mihomo/component/resolver"
	"github.com/metacubex/mihomo/config"
	Cst "github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/hub/executor"
	"github.com/metacubex/mihomo/hub/route"
	"github.com/metacubex/mihomo/listener"
	LC "github.com/metacubex/mihomo/listener/config"
	"github.com/metacubex/mihomo/listener/sing_tun"
	"github.com/metacubex/mihomo/log"
	"github.com/metacubex/mihomo/tunnel"
	"github.com/metacubex/mihomo/tunnel/statistic"
)

type startParams struct {
	ConfigPath     string `json:"configPath"`
	OverrideJson   string `json:"overrideJson"`
	MetaJson       string `json:"metaJson"`
	TunFd          int    `json:"tunFd"`
	TunStack       string `json:"tunStack"`
	Gateway        string `json:"gateway"`
	Portal         string `json:"portal"`
	Dns            string `json:"dns"`
	Mtu            uint32 `json:"mtu"`
	ControllerAddr string `json:"controllerAddr"`
	Secret         string `json:"secret"`
	DnsHijack      bool   `json:"dnsHijack"`
	Mode           string `json:"mode"`
}

type overridePayload struct {
	HttpPort             int    `json:"httpPort"`
	SocksPort            int    `json:"socksPort"`
	MixedPort            int    `json:"mixedPort"`
	RedirectPort         int    `json:"redirectPort"`
	TproxyPort           int    `json:"tproxyPort"`
	Authentication       string `json:"authentication"`
	AllowLan             string `json:"allowLan"`
	Ipv6                 string `json:"ipv6"`
	BindAddress          string `json:"bindAddress"`
	LogLevel             string `json:"logLevel"`
	ControllerPort       int    `json:"controllerPort"`
	Hosts                string `json:"hosts"`
	DnsEnable            string `json:"dnsEnable"`
	DnsPreferH3          string `json:"dnsPreferH3"`
	DnsListen            string `json:"dnsListen"`
	DnsIpv6              string `json:"dnsIpv6"`
	DnsUseHosts          string `json:"dnsUseHosts"`
	DnsEnhancedMode      string `json:"dnsEnhancedMode"`
	AppendSystemDns      bool   `json:"appendSystemDns"`
	DnsNameserver        string `json:"dnsNameserver"`
	DnsFallback          string `json:"dnsFallback"`
	DnsDefaultNameserver string `json:"dnsDefaultNameserver"`
	FakeIpFilter         string `json:"fakeIpFilter"`
	FakeIpFilterMode     string `json:"fakeIpFilterMode"`
	DnsFallbackGeoip     string `json:"dnsFallbackGeoip"`
	DnsFallbackGeoipCode string `json:"dnsFallbackGeoipCode"`
	DnsFallbackDomain    string `json:"dnsFallbackDomain"`
	DnsFallbackIpcidr    string `json:"dnsFallbackIpcidr"`
}

type metaPayload struct {
	UnifiedDelay            string `json:"unifiedDelay"`
	GeodataMode             string `json:"geodataMode"`
	TcpConcurrent           string `json:"tcpConcurrent"`
	FindProcessMode         string `json:"findProcessMode"`
	SnifferEnable           string `json:"snifferEnable"`
	SnifferHttpPorts        string `json:"snifferHttpPorts"`
	SnifferHttpOverrideDest string `json:"snifferHttpOverrideDest"`
	SnifferTlsPorts         string `json:"snifferTlsPorts"`
	SnifferTlsOverrideDest  string `json:"snifferTlsOverrideDest"`
	SnifferQuicPorts        string `json:"snifferQuicPorts"`
	SnifferQuicOverrideDest string `json:"snifferQuicOverrideDest"`
	SnifferForceDnsMapping  string `json:"snifferForceDnsMapping"`
	SnifferParsePureIp      string `json:"snifferParsePureIp"`
	SnifferOverrideDest     string `json:"snifferOverrideDest"`
	SnifferForceDomain      string `json:"snifferForceDomain"`
	SnifferSkipDomain       string `json:"snifferSkipDomain"`
	SnifferSkipSrcAddress   string `json:"snifferSkipSrcAddress"`
	SnifferSkipDstAddress   string `json:"snifferSkipDstAddress"`
	GeoIpUrl                string `json:"geoIpUrl"`
	MmdbUrl                 string `json:"mmdbUrl"`
	GeoSiteUrl              string `json:"geoSiteUrl"`
}

type logEntry struct {
	Seq     int64  `json:"seq"`
	Time    string `json:"time"`
	Level   string `json:"level"`
	Payload string `json:"payload"`
}

type logQueryResponse struct {
	Logs    []logEntry `json:"logs"`
	LastSeq int64      `json:"lastSeq"`
}

type statsResponse struct {
	Running     bool   `json:"running"`
	UpNow       int64  `json:"upNow"`
	DownNow     int64  `json:"downNow"`
	UpTotal     int64  `json:"upTotal"`
	DownTotal   int64  `json:"downTotal"`
	Connections int    `json:"connections"`
	Memory      uint64 `json:"memory"`
	Mode        string `json:"mode"`
	UptimeSec   int64  `json:"uptimeSec"`
	CoreVersion string `json:"coreVersion"`
}

const maxLogEntries = 500

var (
	initOnce    sync.Once
	routeOnce   sync.Once
	stateMu     sync.Mutex
	tunListener *sing_tun.Listener
	isRunning   bool
	startedAt   time.Time

	logMu   sync.Mutex
	logSeq  int64
	logRing = make([]logEntry, 0, maxLogEntries)
)

func appendLog(level, payload string) {
	nowStr := time.Now().Format("15:04:05")
	logMu.Lock()
	logSeq++
	entry := logEntry{
		Seq:     logSeq,
		Time:    nowStr,
		Level:   level,
		Payload: payload,
	}
	if len(logRing) >= maxLogEntries {
		copy(logRing, logRing[1:])
		logRing[maxLogEntries-1] = entry
	} else {
		logRing = append(logRing, entry)
	}
	logMu.Unlock()
}

func getLogsSince(sinceSeq int64, maxCount int) logQueryResponse {
	if maxCount <= 0 || maxCount > maxLogEntries {
		maxCount = maxLogEntries
	}
	logMu.Lock()
	defer logMu.Unlock()

	res := make([]logEntry, 0, len(logRing))
	for _, it := range logRing {
		if it.Seq > sinceSeq {
			res = append(res, it)
		}
	}
	if len(res) > maxCount {
		res = res[len(res)-maxCount:]
	}
	return logQueryResponse{
		Logs:    res,
		LastSeq: logSeq,
	}
}

func registerOhosRoutes() {
	routeOnce.Do(func() {
		route.SetEmbedMode(true)
		route.Register(func(r chi.Router) {
			r.Get("/ohos/stats", func(w http.ResponseWriter, req *http.Request) {
				stateMu.Lock()
				running := isRunning
				st := startedAt
				stateMu.Unlock()

				mgr := statistic.DefaultManager
				upNow, downNow := mgr.Now()
				upTotal, downTotal := mgr.Total()
				connCount := 0
				mgr.Range(func(c statistic.Tracker) bool {
					connCount++
					return true
				})
				var uptime int64
				if running && !st.IsZero() {
					uptime = int64(time.Since(st).Seconds())
				}

				render.JSON(w, req, statsResponse{
					Running:     running,
					UpNow:       upNow,
					DownNow:     downNow,
					UpTotal:     upTotal,
					DownTotal:   downTotal,
					Connections: connCount,
					Memory:      mgr.Memory(),
					Mode:        tunnel.Mode().String(),
					UptimeSec:   uptime,
					CoreVersion: Cst.Version,
				})
			})

			r.Get("/ohos/logs", func(w http.ResponseWriter, req *http.Request) {
				var sinceSeq int64
				if s := req.URL.Query().Get("since"); s != "" {
					_, _ = fmt.Sscanf(s, "%d", &sinceSeq)
				}
				limit := 200
				if l := req.URL.Query().Get("limit"); l != "" {
					_, _ = fmt.Sscanf(l, "%d", &limit)
				}
				render.JSON(w, req, getLogsSince(sinceSeq, limit))
			})

			r.Post("/ohos/mode", func(w http.ResponseWriter, req *http.Request) {
				var body struct {
					Mode string `json:"mode"`
				}
				if err := json.NewDecoder(req.Body).Decode(&body); err != nil {
					render.Status(req, 400)
					render.JSON(w, req, map[string]string{"error": "invalid body"})
					return
				}
				mStr := strings.ToLower(strings.TrimSpace(body.Mode))
				if m, ok := tunnel.ModeMapping[mStr]; ok {
					tunnel.SetMode(m)
					log.Infoln("[OHOS] Tunnel mode switched via API to %s", m.String())
					render.JSON(w, req, map[string]string{"mode": m.String()})
					return
				}
				render.Status(req, 400)
				render.JSON(w, req, map[string]string{"error": "invalid mode"})
			})
		})
	})
}

func splitCSV(s string) []string {
	if strings.TrimSpace(s) == "" {
		return nil
	}
	parts := strings.Split(s, ",")
	out := make([]string, 0, len(parts))
	for _, p := range parts {
		t := strings.TrimSpace(p)
		if t != "" {
			out = append(out, t)
		}
	}
	return out
}

func hasGeoIPDat() bool {
	p := Cst.Path.GeoIP()
	if p == "" {
		return false
	}
	st, err := os.Stat(p)
	return err == nil && st.Size() > 1024
}

func applySniffProto(rawCfg *config.RawConfig, proto, portsCSV, overrideStr string) {
	ports := splitCSV(portsCSV)
	hasOv := overrideStr == "true" || overrideStr == "false"
	if len(ports) == 0 && !hasOv {
		return
	}
	if rawCfg.Sniffer.Sniff == nil {
		rawCfg.Sniffer.Sniff = make(map[string]config.RawSniffingConfig)
	}
	sc := rawCfg.Sniffer.Sniff[proto]
	if len(ports) > 0 {
		sc.Ports = ports
	}
	if hasOv {
		b := overrideStr == "true"
		sc.OverrideDest = &b
	}
	rawCfg.Sniffer.Sniff[proto] = sc
}

func applyOverrides(rawCfg *config.RawConfig, overrideJson, metaJson, controllerAddr, secret string) {
	if overrideJson != "" {
		var ov overridePayload
		if err := json.Unmarshal([]byte(overrideJson), &ov); err == nil {
			if ov.HttpPort >= 0 {
				rawCfg.Port = ov.HttpPort
			}
			if ov.SocksPort >= 0 {
				rawCfg.SocksPort = ov.SocksPort
			}
			if ov.MixedPort >= 0 {
				rawCfg.MixedPort = ov.MixedPort
			}
			if ov.RedirectPort >= 0 {
				rawCfg.RedirPort = ov.RedirectPort
			}
			if ov.TproxyPort >= 0 {
				rawCfg.TProxyPort = ov.TproxyPort
			}
			if auth := splitCSV(ov.Authentication); len(auth) > 0 {
				rawCfg.Authentication = auth
			}
			if ov.AllowLan == "true" {
				rawCfg.AllowLan = true
			} else if ov.AllowLan == "false" {
				rawCfg.AllowLan = false
			}
			if ov.Ipv6 == "true" {
				rawCfg.IPv6 = true
			} else if ov.Ipv6 == "false" {
				rawCfg.IPv6 = false
			}
			if strings.TrimSpace(ov.BindAddress) != "" {
				rawCfg.BindAddress = strings.TrimSpace(ov.BindAddress)
			}
			if ov.LogLevel != "" && ov.LogLevel != "default" {
				if lvl, ok := log.LogLevelMapping[strings.ToLower(ov.LogLevel)]; ok {
					rawCfg.LogLevel = lvl
				}
			}
			if hostPairs := splitCSV(ov.Hosts); len(hostPairs) > 0 {
				if rawCfg.Hosts == nil {
					rawCfg.Hosts = make(map[string]any)
				}
				for _, hp := range hostPairs {
					if eqIdx := strings.Index(hp, "="); eqIdx > 0 {
						k := strings.TrimSpace(hp[:eqIdx])
						v := strings.TrimSpace(hp[eqIdx+1:])
						if k != "" && v != "" {
							rawCfg.Hosts[k] = v
						}
					}
				}
			}
			if ov.DnsEnable == "true" {
				rawCfg.DNS.Enable = true
			} else if ov.DnsEnable == "false" {
				rawCfg.DNS.Enable = false
			}
			if ov.DnsPreferH3 == "true" {
				rawCfg.DNS.PreferH3 = true
			} else if ov.DnsPreferH3 == "false" {
				rawCfg.DNS.PreferH3 = false
			}
			if strings.TrimSpace(ov.DnsListen) != "" {
				rawCfg.DNS.Listen = strings.TrimSpace(ov.DnsListen)
			}
			if ov.DnsIpv6 == "true" {
				rawCfg.DNS.IPv6 = true
			} else if ov.DnsIpv6 == "false" {
				rawCfg.DNS.IPv6 = false
			}
			if ov.DnsUseHosts == "true" {
				rawCfg.DNS.UseHosts = true
			} else if ov.DnsUseHosts == "false" {
				rawCfg.DNS.UseHosts = false
			}
			if ov.DnsEnhancedMode != "" && ov.DnsEnhancedMode != "default" {
				if dm, ok := Cst.DNSModeMapping[strings.ToLower(ov.DnsEnhancedMode)]; ok {
					rawCfg.DNS.EnhancedMode = dm
				}
			}
			if ns := splitCSV(ov.DnsNameserver); len(ns) > 0 {
				rawCfg.DNS.NameServer = ns
			}
			if fb := splitCSV(ov.DnsFallback); len(fb) > 0 {
				rawCfg.DNS.Fallback = fb
			}
			if dns := splitCSV(ov.DnsDefaultNameserver); len(dns) > 0 {
				rawCfg.DNS.DefaultNameserver = dns
			}
			if ff := splitCSV(ov.FakeIpFilter); len(ff) > 0 {
				rawCfg.DNS.FakeIPFilter = ff
			}
			if ov.FakeIpFilterMode != "" && ov.FakeIpFilterMode != "default" {
				if fm, ok := Cst.FilterModeMapping[strings.ToLower(ov.FakeIpFilterMode)]; ok {
					rawCfg.DNS.FakeIPFilterMode = fm
				}
			}
			if ov.DnsFallbackGeoip == "true" {
				rawCfg.DNS.FallbackFilter.GeoIP = true
			} else if ov.DnsFallbackGeoip == "false" {
				rawCfg.DNS.FallbackFilter.GeoIP = false
			}
			if strings.TrimSpace(ov.DnsFallbackGeoipCode) != "" {
				rawCfg.DNS.FallbackFilter.GeoIPCode = strings.TrimSpace(ov.DnsFallbackGeoipCode)
			}
			if fd := splitCSV(ov.DnsFallbackDomain); len(fd) > 0 {
				rawCfg.DNS.FallbackFilter.Domain = fd
			}
			if fi := splitCSV(ov.DnsFallbackIpcidr); len(fi) > 0 {
				rawCfg.DNS.FallbackFilter.IPCIDR = fi
			}
		}
	}

	if metaJson != "" {
		var meta metaPayload
		if err := json.Unmarshal([]byte(metaJson), &meta); err == nil {
			if meta.UnifiedDelay == "true" {
				rawCfg.UnifiedDelay = true
			} else if meta.UnifiedDelay == "false" {
				rawCfg.UnifiedDelay = false
			}
			if meta.GeodataMode == "true" {
				rawCfg.GeodataMode = true
			} else if meta.GeodataMode == "false" {
				rawCfg.GeodataMode = false
			}
			if meta.TcpConcurrent == "true" {
				rawCfg.TCPConcurrent = true
			} else if meta.TcpConcurrent == "false" {
				rawCfg.TCPConcurrent = false
			}
			if meta.FindProcessMode != "" && meta.FindProcessMode != "default" {
				var fpm process.FindProcessMode
				if err := fpm.Set(meta.FindProcessMode); err == nil {
					rawCfg.FindProcessMode = fpm
				}
			}
			if meta.SnifferEnable == "true" {
				rawCfg.Sniffer.Enable = true
			} else if meta.SnifferEnable == "false" {
				rawCfg.Sniffer.Enable = false
			}
			applySniffProto(rawCfg, "HTTP", meta.SnifferHttpPorts, meta.SnifferHttpOverrideDest)
			applySniffProto(rawCfg, "TLS", meta.SnifferTlsPorts, meta.SnifferTlsOverrideDest)
			applySniffProto(rawCfg, "QUIC", meta.SnifferQuicPorts, meta.SnifferQuicOverrideDest)
			if meta.SnifferForceDnsMapping == "true" {
				rawCfg.Sniffer.ForceDnsMapping = true
			} else if meta.SnifferForceDnsMapping == "false" {
				rawCfg.Sniffer.ForceDnsMapping = false
			}
			if meta.SnifferParsePureIp == "true" {
				rawCfg.Sniffer.ParsePureIp = true
			} else if meta.SnifferParsePureIp == "false" {
				rawCfg.Sniffer.ParsePureIp = false
			}
			if meta.SnifferOverrideDest == "true" {
				rawCfg.Sniffer.OverrideDest = true
			} else if meta.SnifferOverrideDest == "false" {
				rawCfg.Sniffer.OverrideDest = false
			}
			if fd := splitCSV(meta.SnifferForceDomain); len(fd) > 0 {
				rawCfg.Sniffer.ForceDomain = fd
			}
			if sd := splitCSV(meta.SnifferSkipDomain); len(sd) > 0 {
				rawCfg.Sniffer.SkipDomain = sd
			}
			if ss := splitCSV(meta.SnifferSkipSrcAddress); len(ss) > 0 {
				rawCfg.Sniffer.SkipSrcAddress = ss
			}
			if sd := splitCSV(meta.SnifferSkipDstAddress); len(sd) > 0 {
				rawCfg.Sniffer.SkipDstAddress = sd
			}
			if strings.TrimSpace(meta.GeoIpUrl) != "" {
				rawCfg.GeoXUrl.GeoIp = strings.TrimSpace(meta.GeoIpUrl)
			}
			if strings.TrimSpace(meta.MmdbUrl) != "" {
				rawCfg.GeoXUrl.Mmdb = strings.TrimSpace(meta.MmdbUrl)
			}
			if strings.TrimSpace(meta.GeoSiteUrl) != "" {
				rawCfg.GeoXUrl.GeoSite = strings.TrimSpace(meta.GeoSiteUrl)
			}
		}
	}

	// Prevent mihomo from attempting a blocking GitHub download when GeoIP.dat is not bundled
	if rawCfg.GeodataMode && !hasGeoIPDat() {
		rawCfg.GeodataMode = false
		geodata.SetGeodataMode(false)
	}

	// Ensure DNS is active in TUN mode so DNS hijack and fake-ip work seamlessly
	if !rawCfg.DNS.Enable {
		rawCfg.DNS.Enable = true
	}
	if len(rawCfg.DNS.NameServer) == 0 {
		rawCfg.DNS.NameServer = []string{"223.5.5.5", "119.29.29.29"}
	}

	// Disable embedded config-driven TUN (we attach the HarmonyOS VpnExtension fd directly)
	rawCfg.Tun.Enable = false
	rawCfg.Profile.StoreSelected = true
	rawCfg.Profile.StoreFakeIP = true
	rawCfg.ExternalController = controllerAddr
	rawCfg.Secret = secret
}

func startTunInterface(p startParams) (*sing_tun.Listener, error) {
	if p.TunFd <= 0 {
		return nil, nil
	}

	tunStack, ok := Cst.StackTypeMapping[strings.ToLower(strings.TrimSpace(p.TunStack))]
	if !ok {
		tunStack = Cst.TunMips
	}

	var prefix4 []netip.Prefix
	var prefix6 []netip.Prefix
	for _, gw := range splitCSV(p.Gateway) {
		pref, err := netip.ParsePrefix(gw)
		if err != nil {
			return nil, fmt.Errorf("invalid tun gateway prefix %q: %w", gw, err)
		}
		if pref.Addr().Is4() {
			prefix4 = append(prefix4, pref)
		} else {
			prefix6 = append(prefix6, pref)
		}
	}

	var dnsHijack []string
	if p.DnsHijack {
		dnsHijack = append(dnsHijack, "any:53")
	} else {
		for _, d := range splitCSV(p.Dns) {
			dnsHijack = append(dnsHijack, net.JoinHostPort(d, "53"))
		}
	}

	mtu := p.Mtu
	if mtu < 576 || mtu > 1500 {
		mtu = 1500
	}

	options := LC.Tun{
		Enable:              true,
		Device:              sing_tun.InterfaceName,
		Stack:               tunStack,
		DNSHijack:           dnsHijack,
		AutoRoute:           false,
		AutoDetectInterface: false,
		Inet4Address:        prefix4,
		Inet6Address:        prefix6,
		MTU:                 mtu,
		FileDescriptor:      p.TunFd,
	}

	return sing_tun.New(options, tunnel.Tunnel)
}

func loadAndApplyConfig(p startParams) error {
	if strings.TrimSpace(p.ConfigPath) == "" {
		return fmt.Errorf("configPath is empty")
	}
	buf, err := os.ReadFile(p.ConfigPath)
	if err != nil {
		return fmt.Errorf("read config failed: %w", err)
	}
	if len(buf) == 0 {
		return fmt.Errorf("config file is empty")
	}

	rawCfg, err := config.UnmarshalRawConfig(buf)
	if err != nil {
		return fmt.Errorf("yaml unmarshal failed: %w", err)
	}

	applyOverrides(rawCfg, p.OverrideJson, p.MetaJson, p.ControllerAddr, p.Secret)

	mStr := strings.ToLower(strings.TrimSpace(p.Mode))
	if m, ok := tunnel.ModeMapping[mStr]; ok {
		rawCfg.Mode = m
	}

	cfg, err := config.ParseRawConfig(rawCfg)
	if err != nil {
		return fmt.Errorf("config parse failed: %w", err)
	}

	executor.ApplyConfig(cfg, true)
	if m, ok := tunnel.ModeMapping[mStr]; ok {
		tunnel.SetMode(m)
	}
	return nil
}

func stopAllInternal() {
	stateMu.Lock()
	tl := tunListener
	tunListener = nil
	isRunning = false
	stateMu.Unlock()

	if tl != nil {
		_ = tl.Close()
	}

	route.ReCreateServer(&route.Config{})

	listener.ReCreateHTTP(0, tunnel.Tunnel)
	listener.ReCreateSocks(0, tunnel.Tunnel)
	listener.ReCreateRedir(0, tunnel.Tunnel)
	listener.ReCreateTProxy(0, tunnel.Tunnel)
	listener.ReCreateMixed(0, tunnel.Tunnel)
	listener.PatchInboundListeners(nil, tunnel.Tunnel, true)

	statistic.DefaultManager.Range(func(c statistic.Tracker) bool {
		_ = c.Close()
		return true
	})

	executor.Shutdown()
	runtime.GC()
}

const mihomoCoreVersion = "mihomo v1.19.35 (af0c8cd6)"

//export ClashInit
func ClashInit(homeDir, versionName *C.char) C.int {
	home := C.GoString(homeDir)
	_ = C.GoString(versionName)
	if home != "" {
		Cst.SetHomeDir(home)
		geodata.SetGeodataMode(hasGeoIPDat())
	}
	Cst.Version = mihomoCoreVersion

	dialer.DefaultSocketHook = func(network, address string, conn syscall.RawConn) error {
		return conn.Control(func(fd uintptr) {
			C.ohos_invoke_protect(C.int(fd))
		})
	}

	registerOhosRoutes()

	initOnce.Do(func() {
		sub := log.Subscribe()
		go func() {
			for ev := range sub {
				appendLog(ev.LogLevel.String(), ev.Payload)
			}
		}()
	})

	return 0
}

//export ClashStart
func ClashStart(paramsJson *C.char) *C.char {
	var p startParams
	if err := json.Unmarshal([]byte(C.GoString(paramsJson)), &p); err != nil {
		return C.CString("invalid start params: " + err.Error())
	}

	stopAllInternal()
	statistic.DefaultManager.ResetStatistic()
	iface.FlushCache()
	resolver.ClearCache()

	if err := loadAndApplyConfig(p); err != nil {
		return C.CString(err.Error())
	}

	if p.ControllerAddr == "" {
		p.ControllerAddr = "127.0.0.1:19090"
	}
	route.ReCreateServer(&route.Config{
		Addr:   p.ControllerAddr,
		Secret: p.Secret,
		Cors: route.Cors{
			AllowOrigins:        []string{"*"},
			AllowPrivateNetwork: true,
		},
	})

	tl, err := startTunInterface(p)
	if err != nil {
		stopAllInternal()
		return C.CString("start tun failed: " + err.Error())
	}

	stateMu.Lock()
	tunListener = tl
	isRunning = true
	startedAt = time.Now()
	stateMu.Unlock()

	log.Infoln("[OHOS] Clash NEXT core started (stack=%s, fd=%d, ctrl=%s)", p.TunStack, p.TunFd, p.ControllerAddr)
	return nil
}

//export ClashStop
func ClashStop() C.int {
	stopAllInternal()
	return 0
}

//export ClashReloadConfig
func ClashReloadConfig(paramsJson *C.char) *C.char {
	var p startParams
	if err := json.Unmarshal([]byte(C.GoString(paramsJson)), &p); err != nil {
		return C.CString("invalid reload params: " + err.Error())
	}

	if err := loadAndApplyConfig(p); err != nil {
		return C.CString(err.Error())
	}
	// Existing streams still use the outbound selected by the previous configuration.
	ClashNetworkChanged()
	log.Infoln("[OHOS] Configuration hot-reloaded")
	return nil
}

//export ClashNetworkChanged
func ClashNetworkChanged() {
	iface.FlushCache()
	resolver.ClearCache()
	resolver.ResetConnection()
	statistic.DefaultManager.Range(func(c statistic.Tracker) bool {
		_ = c.Close()
		return true
	})
}

//export ClashBackupCrypt
func ClashBackupCrypt(password, data *C.char, encrypt C.int) *C.char {
	out, err := backupCrypt(C.GoString(password), C.GoString(data), encrypt != 0)
	if err != nil {
		return nil
	}
	return C.CString(out)
}

//export ClashValidateConfig
func ClashValidateConfig(homeDir, configPath *C.char, proxyCount, groupCount, ruleCount *C.int32_t) *C.char {
	home := C.GoString(homeDir)
	if home != "" {
		Cst.SetHomeDir(home)
	}
	path := C.GoString(configPath)
	buf, err := os.ReadFile(path)
	if err != nil {
		return C.CString(err.Error())
	}
	if len(buf) == 0 {
		return C.CString("configuration file is empty")
	}

	rawCfg, err := config.UnmarshalRawConfig(buf)
	if err != nil {
		return C.CString(err.Error())
	}

	if !hasGeoIPDat() {
		rawCfg.GeodataMode = false
		geodata.SetGeodataMode(false)
	}
	rawCfg.GeoAutoUpdate = false

	if proxyCount != nil {
		*proxyCount = C.int32_t(len(rawCfg.Proxy))
	}
	if groupCount != nil {
		*groupCount = C.int32_t(len(rawCfg.ProxyGroup))
	}
	if ruleCount != nil {
		*ruleCount = C.int32_t(len(rawCfg.Rule))
	}

	if _, err := config.ParseRawConfig(rawCfg); err != nil {
		return C.CString(err.Error())
	}
	return nil
}

//export ClashSetMode
func ClashSetMode(mode *C.char) C.int {
	mStr := strings.ToLower(strings.TrimSpace(C.GoString(mode)))
	if m, ok := tunnel.ModeMapping[mStr]; ok {
		tunnel.SetMode(m)
		log.Infoln("[OHOS] Tunnel mode switched to %s", m.String())
		return 0
	}
	return -1
}

//export ClashQueryTraffic
func ClashQueryTraffic(upNow, downNow, upTotal, downTotal *C.uint64_t) {
	uNow, dNow := statistic.DefaultManager.Now()
	uTot, dTot := statistic.DefaultManager.Total()
	if upNow != nil {
		*upNow = C.uint64_t(uNow)
	}
	if downNow != nil {
		*downNow = C.uint64_t(dNow)
	}
	if upTotal != nil {
		*upTotal = C.uint64_t(uTot)
	}
	if downTotal != nil {
		*downTotal = C.uint64_t(dTot)
	}
}

//export ClashQueryLogs
func ClashQueryLogs(sinceSeq C.int64_t, maxCount C.int32_t) *C.char {
	resp := getLogsSince(int64(sinceSeq), int(maxCount))
	b, err := json.Marshal(resp)
	if err != nil {
		return C.CString(`{"logs":[],"lastSeq":0}`)
	}
	return C.CString(string(b))
}

//export ClashGetVersion
func ClashGetVersion() *C.char {
	if Cst.Version != "" && Cst.Version != "1.10.0" {
		return C.CString(Cst.Version)
	}
	return C.CString(mihomoCoreVersion)
}

//export ClashFreeString
func ClashFreeString(p *C.char) {
	if p != nil {
		C.free(unsafe.Pointer(p))
	}
}

func main() {}
