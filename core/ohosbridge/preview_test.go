package main

import (
	"context"
	"encoding/json"
	"github.com/metacubex/mihomo/config"
	C "github.com/metacubex/mihomo/constant"
	_ "github.com/metacubex/mihomo/hub/executor"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"sync/atomic"
	"testing"
	"time"
)

func TestPreview(t *testing.T) {
	home := t.TempDir()
	C.SetHomeDir(home)
	os.WriteFile(filepath.Join(home, "cached.yaml"), []byte("proxies:\n  - {name: Cached, type: direct}\n"), 0600)
	var count atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		count.Add(1)
		time.Sleep(time.Millisecond * 10)
		w.WriteHeader(204)
	}))
	defer srv.Close()
	for _, tc := range []struct {
		choice   string
		names    []string
		expected string
		requests int32
	}{
		{"B", nil, "B", 0}, {"B", []string{"A", "B", "B", "Cached"}, "B", 6}, {"Removed", nil, "A", 0},
	} {
		count.Store(0)
		raw, err := config.UnmarshalRawConfig([]byte(`unified-delay: true
proxies:
  - {name: A, type: direct}
  - {name: B, type: direct}
proxy-providers:
  local:
    type: file
    path: cached.yaml
proxy-groups:
  - {name: Pick, type: select, proxies: [A,B], use: [local]}
`))
		if err != nil {
			t.Fatal(err)
		}
		out, err := runPreview(context.Background(), raw, `[{"group":"Pick","node":"`+tc.choice+`"}]`, srv.URL, tc.names)
		if err != nil {
			t.Fatal(err)
		}
		var parsed struct {
			Proxies map[string]struct {
				Now     string
				All     []string
				History []struct{ Delay int }
			}
		}
		if err = json.Unmarshal(out, &parsed); err != nil {
			t.Fatal(err)
		}
		pick := parsed.Proxies["Pick"]
		t.Log(pick.Now, pick.All, count.Load(), parsed.Proxies["A"].History)
		if pick.Now != tc.expected || len(pick.All) != 3 || count.Load() != tc.requests {
			t.Fail()
		}
	}
}
