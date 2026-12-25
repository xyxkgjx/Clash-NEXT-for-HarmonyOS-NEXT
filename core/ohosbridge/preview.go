package main

import (
	"context"
	"encoding/json"
	"github.com/metacubex/mihomo/adapter"
	"github.com/metacubex/mihomo/adapter/outboundgroup"
	"github.com/metacubex/mihomo/common/yaml"
	"github.com/metacubex/mihomo/component/resolver"
	"github.com/metacubex/mihomo/config"
	C "github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/dns"
	"os"
	"sync"
	"time"
)

type nodeChoice struct{ Group, Node string }

// Validate membership again after a subscription refresh, including provider updates.
func restoreChoices(proxies map[string]C.Proxy, saved string) {
	var choices []nodeChoice
	if json.Unmarshal([]byte(saved), &choices) != nil {
		return
	}
	for _, choice := range choices {
		group := proxies[choice.Group]
		if group == nil {
			continue
		}
		selector, ok := group.Adapter().(interface {
			outboundgroup.SelectAble
			Proxies() []C.Proxy
		})
		if !ok {
			continue
		}
		for _, node := range selector.Proxies() {
			if node.Name() == choice.Node {
				selector.ForceSet(choice.Node)
				break
			}
		}
	}
}

// Read only local provider data. Initial() would also schedule health checks,
// start update timers and open the VPN process's persistent cache.
func previewProviders(raw *config.RawConfig) {
	for _, p := range raw.ProxyProvider {
		if p["type"] != "http" && p["type"] != "file" {
			continue
		}
		path, _ := p["path"].(string)
		if path != "" {
			path = C.Path.Resolve(path)
		} else if url, ok := p["url"].(string); ok {
			path = C.Path.GetPathByHash("proxies", url)
		}
		if path == "" || !C.Path.IsSafePath(path) {
			continue
		}
		buf, err := os.ReadFile(path)
		if err != nil {
			continue
		}
		var doc struct{ Proxies []map[string]any }
		if yaml.Unmarshal(buf, &doc) == nil && len(doc.Proxies) > 0 {
			p["type"] = "inline"
			p["payload"] = doc.Proxies
		}
	}
}

var previewMu sync.Mutex
var cancelMu sync.Mutex
var cancelTest context.CancelFunc

func stopPreview() {
	cancelMu.Lock()
	defer cancelMu.Unlock()
	if cancelTest != nil {
		cancelTest()
	}
}

// The UI process never applies a VPN configuration or creates listeners.
// One request owns its parsed adapters and bounded workers until completion.
func runPreview(ctx context.Context, raw *config.RawConfig, saved, url string, names []string) ([]byte, error) {
	raw.Profile.StoreFakeIP = false
	raw.Profile.StoreSelected = false
	raw.GeoAutoUpdate = false
	raw.Rule = nil
	raw.SubRules = nil
	raw.Sniffer.Enable = false
	previewProviders(raw)
	cfg, err := config.ParseRawConfig(raw)
	if err != nil {
		return nil, err
	}
	for _, p := range cfg.Providers {
		if c, ok := p.(interface{ Close() error }); ok {
			defer c.Close()
		}
	}
	for _, p := range cfg.RuleProviders {
		if c, ok := p.(interface{ Close() error }); ok {
			defer c.Close()
		}
	}
	restoreChoices(cfg.Proxies, saved)
	nodes := make(map[string]C.Proxy)
	for name, p := range cfg.Proxies {
		nodes[name] = p
	}
	for _, provider := range cfg.Providers {
		for _, p := range provider.Proxies() {
			if nodes[p.Name()] == nil {
				nodes[p.Name()] = p
			}
		}
	}
	if len(names) > 0 {
		// Shut down reusable outbound transports (QUIC, multiplexing, etc.)
		// as soon as this foreground test ends.
		defer func() {
			for _, node := range nodes {
				_ = node.Close()
			}
		}()
		restore := previewResolvers(cfg, raw)
		defer restore()
		queue := make(chan C.Proxy, len(names))
		seen := make(map[string]bool)
		for _, name := range names {
			if p := nodes[name]; p != nil && !seen[name] {
				queue <- p
				seen[name] = true
			}
		}
		close(queue)
		var wg sync.WaitGroup
		for i := 0; i < min(8, len(seen)); i++ {
			wg.Add(1)
			go func() {
				defer wg.Done()
				for p := range queue {
					if ctx.Err() != nil {
						return
					}
					test, cancel := context.WithTimeout(ctx, 5*time.Second)
					_, _ = p.URLTest(test, url, nil)
					cancel()
				}
			}()
		}
		wg.Wait()
	}
	if ctx.Err() != nil {
		return nil, ctx.Err()
	}
	return json.Marshal(map[string]any{"proxies": nodes})
}

func previewResolvers(cfg *config.Config, raw *config.RawConfig) func() {
	oldDelay, oldIPv6 := adapter.UnifiedDelay.Load(), resolver.DisableIPv6
	oldDefault, oldProxy, oldHosts := resolver.DefaultResolver, resolver.ProxyServerHostResolver, resolver.DefaultHosts
	adapter.UnifiedDelay.Store(cfg.General.UnifiedDelay)
	resolver.DisableIPv6 = !cfg.General.IPv6
	resolver.DefaultHosts = resolver.NewHosts(cfg.Hosts)
	d := cfg.DNS
	autoNodeDNS(d, raw.DNS)
	if d.Enable {
		r := dns.NewResolver(dns.Config{Main: d.NameServer, Fallback: d.Fallback, Default: d.DefaultNameserver,
			IPv6: d.IPv6 && cfg.General.IPv6, IPv6Timeout: d.IPv6Timeout, Policy: d.NameServerPolicy,
			ProxyServer: d.ProxyServerNameserver, ProxyServerPolicy: d.ProxyServerPolicy,
			FallbackIPFilter: d.FallbackIPFilter, FallbackDomainFilter: d.FallbackDomainFilter,
			CacheAlgorithm: d.CacheAlgorithm, CacheMaxSize: d.CacheMaxSize})
		resolver.DefaultResolver = r
		resolver.ProxyServerHostResolver = r.Resolver
		if r.ProxyResolver.Invalid() {
			resolver.ProxyServerHostResolver = r.ProxyResolver
		}
	}
	return func() {
		adapter.UnifiedDelay.Store(oldDelay)
		resolver.DisableIPv6 = oldIPv6
		resolver.DefaultResolver, resolver.ProxyServerHostResolver, resolver.DefaultHosts = oldDefault, oldProxy, oldHosts
	}
}
