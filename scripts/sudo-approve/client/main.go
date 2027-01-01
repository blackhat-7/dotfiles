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
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"regexp"
	"strings"
	"time"
)

const config = "/etc/approve/"
const endpoint = "https://ntfy.imrtl.dev/approve/v1/"
const maxBody = 96 << 10

type request struct {
	ID      string `json:"id"`
	Title   string `json:"title"`
	Message string `json:"message"`
	Expires int64  `json:"expires"`
	Reason  string `json:"reason"`
}

type decision struct {
	Payload   []byte `json:"payload"`
	Decision  string `json:"decision"`
	Signature []byte `json:"signature"`
}

var (
	reasonPattern  = regexp.MustCompile("^[ -~]{1,140}$")
	idPattern      = regexp.MustCompile("^[0-9a-f]{32}$")
	titlePattern   = regexp.MustCompile("^sudo on [A-Za-z0-9._-]+ by [A-Za-z0-9._?-]+$")
	messagePattern = regexp.MustCompile("^[ -~]+\n\nfrom: [ -~]*$")
)

func (r request) valid(now int64, limit int) bool {
	command, caller, _ := strings.Cut(r.Message, "\n\nfrom: ")
	return reasonPattern.MatchString(r.Reason) && strings.TrimSpace(r.Reason) != "" && idPattern.MatchString(r.ID) && r.Expires > now && r.Expires <= now+75 &&
		len(r.Title) <= 255 && titlePattern.MatchString(r.Title) &&
		len(command) <= limit && len(caller) <= 1024 && messagePattern.MatchString(r.Message)
}

type client struct {
	token    string
	mac      ed25519.PublicKey
	phone    *ecdsa.PublicKey
	watchKey *ecdsa.PublicKey
}

func readKey(path string, size int) ([]byte, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	key, err := base64.StdEncoding.DecodeString(strings.TrimSpace(string(data)))
	if err != nil || len(key) != size {
		return nil, errors.New("invalid key in " + path)
	}
	return key, nil
}

func loadP256(path string) (*ecdsa.PublicKey, error) {
	raw, err := readKey(path, 65)
	if err != nil {
		return nil, err
	}
	x, y := elliptic.Unmarshal(elliptic.P256(), raw)
	if x == nil {
		return nil, errors.New("invalid public key in " + path)
	}
	return &ecdsa.PublicKey{Curve: elliptic.P256(), X: x, Y: y}, nil
}

func load(dir string) (*client, error) {
	data, err := os.ReadFile(dir + "host-token")
	if err != nil {
		return nil, err
	}
	token := strings.TrimSpace(string(data))
	if _, err = hex.DecodeString(token); err != nil || len(token) != 64 {
		return nil, errors.New("invalid host token")
	}
	mac, err := readKey(dir+"mac.pub", ed25519.PublicKeySize)
	if err != nil {
		return nil, err
	}
	phone, err := loadP256(dir + "phone.pub")
	if err != nil {
		return nil, err
	}
	watch, err := loadP256(dir + "watch.pub")
	if err != nil && !os.IsNotExist(err) {
		return nil, err
	}
	return &client{token: token, mac: mac, phone: phone, watchKey: watch}, nil
}

var httpClient = &http.Client{
	Transport:     &http.Transport{ForceAttemptHTTP2: true},
	CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
}

func (c *client) call(ctx context.Context, path string, data []byte) ([]byte, error) {
	method := "POST"
	if data == nil {
		method = "GET"
	}
	req, err := http.NewRequestWithContext(ctx, method, endpoint+path, bytes.NewReader(data))
	if err != nil {
		return nil, err
	}
	req.Header.Set("Authorization", "Bearer "+c.token)
	req.Header.Set("Content-Type", "application/json")
	resp, err := httpClient.Do(req)
	if err != nil {
		return nil, errors.New("approval relay unavailable or timed out")
	}
	defer resp.Body.Close()
	if resp.StatusCode == 204 {
		return nil, nil
	}
	if resp.StatusCode != 200 {
		return nil, fmt.Errorf("approval relay HTTP %d", resp.StatusCode)
	}
	out, err := io.ReadAll(io.LimitReader(resp.Body, maxBody+1))
	if err != nil || len(out) > maxBody {
		return nil, errors.New("invalid approval response")
	}
	return out, nil
}

func (c *client) verify(payload, raw []byte) error {
	var d decision
	if json.Unmarshal(raw, &d) != nil || !bytes.Equal(payload, d.Payload) ||
		(d.Decision != "yes" && d.Decision != "no") {
		return errors.New("invalid approval response")
	}
	msg := append([]byte(d.Decision+"\n"), payload...)
	digest := sha256.Sum256(msg)
	if !ed25519.Verify(c.mac, msg, d.Signature) && !ecdsa.VerifyASN1(c.phone, digest[:], d.Signature) &&
		(c.watchKey == nil || !ecdsa.VerifyASN1(c.watchKey, digest[:], d.Signature)) {
		return errors.New("invalid approval signature")
	}
	if d.Decision != "yes" {
		return errors.New("denied by user")
	}
	return nil
}

func (c *client) ask(input io.Reader) error {
	var r request
	data, err := io.ReadAll(io.LimitReader(input, maxBody+1))
	if err != nil || len(data) > maxBody || json.Unmarshal(data, &r) != nil {
		return errors.New("invalid command input")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 70*time.Second)
	defer cancel()
	var nonce [16]byte
	rand.Read(nonce[:])
	r.ID = hex.EncodeToString(nonce[:])
	now := time.Now().Unix()
	r.Expires = now + 70
	if !reasonPattern.MatchString(r.Reason) || strings.TrimSpace(r.Reason) == "" {
		return errors.New("set APPROVE_REASON to a short purpose (1-140 printable ASCII characters)")
	}
	if !r.valid(now, 8192) {
		return errors.New("invalid command or command exceeds 8192 bytes")
	}
	payload, _ := json.Marshal(r)
	raw, err := c.call(ctx, "request", payload)
	if err != nil {
		return err
	}
	if err = c.verify(payload, raw); err != nil {
		return err
	}
	if ctx.Err() != nil || time.Now().Unix() >= r.Expires {
		return errors.New("approval expired")
	}
	return nil
}

func run(args []string) error {
	if len(args) == 1 && args[0] == "keygen" {
		return keygen(config)
	}
	c, err := load(config)
	if err != nil {
		return err
	}
	if len(args) == 1 && args[0] == "ask" {
		return c.ask(os.Stdin)
	}
	if len(args) == 2 && args[0] == "watch" {
		return c.watch(args[1])
	}
	return errors.New("expected ask, watch BOX or keygen")
}

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
