package main

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/pbkdf2"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"strings"
	"unicode/utf8"
)

const backupMagic = "CLASHNEXT1"
const backupLimit = 32 << 20

func backupCrypt(password, input string, encrypt bool) (string, error) {
	bad := errors.New("invalid backup")
	if len(password) < 8 || len(input) == 0 || len(input) > 2*backupLimit {
		return "", bad
	}
	var header, data []byte
	if encrypt {
		if len(input) > backupLimit {
			return "", bad
		}
		header = make([]byte, len(backupMagic)+16)
		copy(header, backupMagic)
		rand.Read(header[len(backupMagic):])
	} else {
		buf, err := base64.StdEncoding.DecodeString(input)
		n := len(backupMagic) + 16
		if err != nil || len(buf) < n+28 || len(buf) > backupLimit+n+28 || string(buf[:len(backupMagic)]) != backupMagic {
			return "", bad
		}
		header, data = buf[:n], buf[n:]
	}
	key, err := pbkdf2.Key(sha256.New, password, header[len(backupMagic):], 600000, 32)
	if err != nil {
		return "", bad
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return "", bad
	}
	g, err := cipher.NewGCM(block)
	if err != nil {
		return "", bad
	}
	if encrypt {
		nonce := make([]byte, g.NonceSize())
		rand.Read(nonce)
		out := append(header, nonce...)
		return base64.StdEncoding.EncodeToString(g.Seal(out, nonce, []byte(input), header)), nil
	}
	plain, err := g.Open(nil, data[:g.NonceSize()], data[g.NonceSize():], header)
	if err != nil || !utf8.Valid(plain) || strings.IndexByte(string(plain), 0) >= 0 {
		return "", bad
	}
	return string(plain), nil
}
