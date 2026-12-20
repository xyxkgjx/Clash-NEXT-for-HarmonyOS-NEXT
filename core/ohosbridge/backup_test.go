package main

import (
	"encoding/base64"
	"strings"
	"testing"
)

func TestBackupRoundTrip(t *testing.T) {
	const password = "自设备份密码-103"
	const profile = "代理配置\nproxies: []\nrules: [MATCH,DIRECT]"
	a, err := backupCrypt(password, profile, true)
	if err != nil {
		t.Fatal(err)
	}
	b, err := backupCrypt(password, profile, true)
	if err != nil || a == b {
		t.Fatal("salt or nonce reused")
	}
	decoded, err := base64.StdEncoding.DecodeString(a)
	if err != nil || strings.Contains(string(decoded), password) || strings.Contains(string(decoded), "proxies") {
		t.Fatal("invalid envelope")
	}
	if plain, err := backupCrypt(password, a, false); err != nil || plain != profile {
		t.Fatal("round trip failed")
	}
	decoded[len(decoded)-1] ^= 1
	for _, tc := range []struct{ name, pass, input string }{
		{"password", password + "!", a},
		{"modified", password, base64.StdEncoding.EncodeToString(decoded)},
		{"truncated", password, a[:12]},
		{"invalid", password, "!not a backup"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if plain, err := backupCrypt(tc.pass, tc.input, false); err == nil || plain != "" {
				t.Fatal("invalid archive accepted")
			}
		})
	}
}
