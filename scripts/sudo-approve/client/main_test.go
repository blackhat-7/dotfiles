package main

import (
	"bytes"
	"context"
	"crypto/ecdsa"
	"crypto/ed25519"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"io"
	"net/http"
	"os"
	"strings"
	"testing"
	"time"
)

type transport func(*http.Request) (*http.Response, error)

func (f transport) RoundTrip(r *http.Request) (*http.Response, error) { return f(r) }

func TestAsk(t *testing.T) {
	dir := t.TempDir() + "/"
	if err := keygen(dir); err != nil {
		t.Fatal(err)
	}
	if err := keygen(dir); err == nil {
		t.Fatal("replaced existing signing key")
	}
	info, err := os.Stat(dir + "mac.seed")
	if err != nil || info.Mode().Perm()&0077 != 0 {
		t.Fatal("private key permissions")
	}
	seed, err := readKey(dir+"mac.seed", 32)
	if err != nil {
		t.Fatal(err)
	}
	mac := ed25519.NewKeyFromSeed(seed)
	phone, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	token := strings.Repeat("a", 64)
	pub := elliptic.Marshal(phone.Curve, phone.X, phone.Y)
	for name, value := range map[string]string{"host-token": token, "phone.pub": base64.StdEncoding.EncodeToString(pub)} {
		if err := os.WriteFile(dir+name, []byte(value+"\n"), 0600); err != nil {
			t.Fatal(err)
		}
	}
	c, err := load(dir)
	if err != nil {
		t.Fatal(err)
	}
	watch, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	pin := elliptic.Marshal(watch.Curve, watch.X, watch.Y)
	if err := os.WriteFile(dir+"watch.pub", []byte(base64.StdEncoding.EncodeToString(pin)), 0600); err != nil {
		t.Fatal(err)
	}
	paired, err := load(dir)
	if err != nil {
		t.Fatal(err)
	}
	previous := httpClient.Transport
	defer func() { httpClient.Transport = previous }()
	const input = `{"title":"sudo on pc by user","reason":"Check the approval flow","message":"sudo true\n\nfrom: agent"}`
	var saved []byte
	for _, test := range []string{"mac", "phone", "watch", "unpaired", "no", "mutate-command", "mutate-reason", "replay", "bad-signature", "unsigned", "wait", "wrong-key", "redirect"} {
		t.Run(test, func(t *testing.T) {
			httpClient.Transport = transport(func(r *http.Request) (*http.Response, error) {
				if r.Header.Get("Authorization") != "Bearer "+token || r.URL.String() != endpoint+"request" || r.Method != "POST" {
					t.Fatal("unexpected outgoing request")
				}
				payload, err := io.ReadAll(r.Body)
				var req request
				if err != nil || json.Unmarshal(payload, &req) != nil || !req.valid(time.Now().Unix(), 8192) || req.Message != "sudo true\n\nfrom: agent" {
					t.Fatal("invalid outgoing payload")
				}
				d := decision{Payload: payload, Decision: "yes"}
				switch test {
				case "no", "wait":
					d.Decision = test
				case "mutate-reason":
					d.Payload = bytes.Replace(payload, []byte("Check the approval flow"), []byte("Something else"), 1)
				case "mutate-command":
					d.Payload = bytes.Replace(payload, []byte("true"), []byte("false"), 1)
				}
				msg := append([]byte(d.Decision+"\n"), d.Payload...)
				d.Signature = ed25519.Sign(mac, msg)
				switch test {
				case "phone", "watch", "unpaired":
					key := phone
					if test != "phone" {
						key = watch
					}
					hash := sha256.Sum256(msg)
					d.Signature, err = ecdsa.SignASN1(rand.Reader, key, hash[:])
					if err != nil {
						t.Fatal(err)
					}
				case "bad-signature":
					d.Signature[2] ^= 1
				case "unsigned":
					d.Signature = nil
				case "wrong-key":
					d.Signature = ed25519.Sign(ed25519.NewKeyFromSeed(make([]byte, 32)), msg)
				}
				out, _ := json.Marshal(d)
				if test == "mac" {
					saved = out
				}
				if test == "replay" {
					out = saved
				}
				resp := &http.Response{StatusCode: 200, Body: io.NopCloser(bytes.NewReader(out))}
				if test == "redirect" {
					resp.StatusCode = 307
					resp.Header = http.Header{"Location": {"https://other.invalid"}}
				}
				return resp, nil
			})
			host := paired
			if test == "unpaired" {
				host = c
			}
			err := host.ask(strings.NewReader(input))
			if (err == nil) != (test == "mac" || test == "phone" || test == "watch") {
				t.Fatalf("unexpected result %v", err)
			}
		})
	}
}

func TestMac(t *testing.T) {
	pub, private, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	w := watcher{client: &client{mac: pub}, key: private, seen: map[string]int64{}}
	req := request{strings.Repeat("a", 32), "sudo on pc by user", "sudo true\n\nfrom: agent", 170, "Check the approval flow"}
	raw, _ := json.Marshal(req)
	if _, ok := w.accept(raw, 100); !ok {
		t.Fatal("rejected fresh request")
	}
	if _, ok := w.accept(raw, 100); ok {
		t.Fatal("accepted duplicate")
	}
	if _, ok := w.accept(raw, 170); ok {
		t.Fatal("accepted expired")
	}
	if _, ok := w.accept(raw, 90); ok {
		t.Fatal("accepted future")
	}
	req.ID = strings.Repeat("b", 32)
	for _, m := range []string{"sudo true\n\nfrom: f\n\nfrom: g", "sudo \x00\n\nfrom: a", "sudo \u202e\n\nfrom: agent", strings.Repeat("a", 301) + "\n\nfrom: f"} {
		req.Message = m
		b, _ := json.Marshal(req)
		if _, ok := w.accept(b, 100); ok {
			t.Fatal("accepted ambiguous or overlong prompt")
		}
	}
	original := httpClient.Transport
	defer func() { httpClient.Transport = original }()
	for _, word := range []string{"wait", "phone", "yes", "no"} {
		sent := false
		httpClient.Transport = transport(func(r *http.Request) (*http.Response, error) {
			var d decision
			if r.URL.String() != endpoint+"mac" || r.Method != "POST" || json.NewDecoder(r.Body).Decode(&d) != nil || d.Decision != word || !bytes.Equal(raw, d.Payload) || !ed25519.Verify(pub, append([]byte(word+"\n"), raw...), d.Signature) {
				t.Fatal("incorrect Mac delivery")
			}
			sent = true
			return &http.Response{StatusCode: 204, Body: http.NoBody}, nil
		})
		w.post(context.Background(), raw, word)
		if !sent {
			t.Fatal("missing Mac post")
		}
	}
}

func TestReasonRequiredBeforeRequest(t *testing.T) {
	for _, reason := range []string{"", "   ", "line\nbreak", strings.Repeat("x", 141), "spoof\u202e"} {
		input, _ := json.Marshal(request{Title: "sudo on pc by user", Message: "sudo true\n\nfrom: agent", Reason: reason})
		c := client{}
		if err := c.ask(bytes.NewReader(input)); err == nil || !strings.Contains(err.Error(), "APPROVE_REASON") {
			t.Fatalf("invalid reason reached relay: %q", reason)
		}
	}
}
