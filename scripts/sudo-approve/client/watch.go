package main

import (
	"bytes"
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"regexp"
	"strconv"
	"strings"
	"syscall"
	"time"
)

func keygen(dir string) error {
	key, private, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		return err
	}
	for _, part := range []struct {
		name string
		data []byte
		mode os.FileMode
	}{
		{"mac.seed", private.Seed(), 0600}, {"mac.pub", key, 0644},
	} {
		f, err := os.OpenFile(dir+part.name, os.O_CREATE|os.O_EXCL|os.O_WRONLY, part.mode)
		if err != nil {
			return err
		}
		_, err = fmt.Fprintln(f, base64.StdEncoding.EncodeToString(part.data))
		closeErr := f.Close()
		if err != nil {
			return err
		}
		if closeErr != nil {
			return closeErr
		}
	}
	return nil
}

type watcher struct {
	*client
	key  ed25519.PrivateKey
	box  string
	seen map[string]int64
}

func (c *client) watch(box string) error {
	seed, err := readKey(config+"mac.seed", ed25519.SeedSize)
	if err != nil {
		return err
	}
	key := ed25519.NewKeyFromSeed(seed)
	if !c.mac.Equal(key.Public()) {
		return errors.New("Mac signing key mismatch")
	}
	w := watcher{c, key, box, make(map[string]int64)}
	for {
		ctx, cancel := context.WithTimeout(context.Background(), 35*time.Second)
		raw, err := c.call(ctx, "mac", nil)
		cancel()
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
			time.Sleep(2 * time.Second)
		} else if len(raw) > 0 {
			w.handle(raw)
		}
	}
}

func (w *watcher) post(ctx context.Context, payload []byte, word string) {
	sig := ed25519.Sign(w.key, append([]byte(word+"\n"), payload...))
	body, _ := json.Marshal(decision{payload, word, sig})
	_, err := w.call(ctx, "mac", body)
	if err != nil && ctx.Err() == nil {
		fmt.Fprintln(os.Stderr, err)
	}
}

// Reject non-canonical JSON so the box always shows what the initiating host sent.
func (w *watcher) accept(payload []byte, now int64) (request, bool) {
	var r request
	if json.Unmarshal(payload, &r) != nil || !r.valid(now, 300) {
		return request{}, false
	}
	canonical, _ := json.Marshal(r)
	if !bytes.Equal(canonical, payload) {
		return request{}, false
	}
	for id, expiry := range w.seen {
		if expiry <= now {
			delete(w.seen, id)
		}
	}
	if w.seen[r.ID] != 0 {
		return request{}, false
	}
	w.seen[r.ID] = r.Expires
	return r, true
}

func (w *watcher) handle(raw []byte) {
	r, ok := w.accept(raw, time.Now().Unix())
	if !ok {
		return
	}
	ctx, cancel := context.WithDeadline(context.Background(), time.Unix(r.Expires, 0))
	defer cancel()
	var console syscall.Stat_t
	if syscall.Stat("/dev/console", &console) != nil || console.Uid == 0 {
		w.post(ctx, raw, "phone")
		return
	}
	command, caller, _ := strings.Cut(r.Message, "\n\nfrom: ")
	text := fmt.Sprintf(`run "%s" %s (from %s)`, strings.TrimPrefix(command, "sudo "), strings.TrimPrefix(r.Title, "sudo "), caller)
	text += "\n\nAgent's reason: " + r.Reason
	cmd := exec.CommandContext(ctx, "/bin/launchctl", "asuser", strconv.Itoa(int(console.Uid)), w.box, "70", text)
	cmd.Env = []string{"PATH=/usr/bin:/bin:/usr/sbin:/sbin"}
	// Also close the child if launchctl is waiting for the dialog.
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
	cmd.Cancel = func() error { return syscall.Kill(-cmd.Process.Pid, syscall.SIGTERM) }
	cmd.WaitDelay = 2 * time.Second
	if cmd.Start() != nil {
		w.post(ctx, raw, "phone")
		return
	}
	ack := "phone"
	if active(ctx) {
		ack = "wait"
	}
	// The relay holds the acknowledgement open until someone else answers.
	go func() {
		w.post(ctx, raw, ack)
		cancel()
	}()
	err := cmd.Wait()
	if ctx.Err() != nil {
		return
	}
	switch {
	case err == nil:
		w.post(ctx, raw, "yes")
	case cmd.ProcessState.ExitCode() == 1:
		w.post(ctx, raw, "no")
	case ack == "wait":
		w.post(ctx, raw, "phone")
	}
}

var idleTime = regexp.MustCompile(`"HIDIdleTime"\s*=\s*(\d+)`)

func active(ctx context.Context) bool {
	ctx, cancel := context.WithTimeout(ctx, time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "/usr/sbin/ioreg", "-c", "IOHIDSystem")
	cmd.Env = []string{"PATH=/usr/bin:/bin:/usr/sbin:/sbin"}
	out, err := cmd.Output()
	if err != nil {
		return false
	}
	match := idleTime.FindSubmatch(out)
	if match == nil {
		return false
	}
	nanos, err := strconv.ParseInt(string(match[1]), 10, 64)
	return err == nil && time.Duration(nanos) < 2*time.Minute
}
