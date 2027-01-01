# Sudo approval

Agent sudo requests on the PC and Mac go directly to the Approve relay. Your own terminal sudo still asks for your password. The helper treats a missing terminal or an AI_AGENT, GEMINI_CLI or APPROVE_REASON environment marker as an agent request.

Every agent command requires a purpose. Use `APPROVE_REASON='Restart the relay to load the updated configuration' sudo systemctl restart approve` as a syntax example. Choose the actual purpose of the command. For SSH, set the variable on the remote machine. Use one line of at most 140 printable ASCII characters. No secrets. Missing or blank reasons fail before the relay sees a request.

The host sends the reason, shell-quoted command, caller, machine, user, a random 128-bit ID and a 70-second deadline over HTTPS. It keeps the connection open and accepts only an exact match signed by the paired phone, Watch or Mac. The Mac signs with Ed25519. The iPhone and Watch use separate Secure Enclave P-256 keys. Each signs the decision, a newline and the original JSON bytes. The host checks both the wall clock and a local deadline.

## Prompts

- The Mac watcher waits for requests using an outbound connection. If the Mac is active it gets a 10-second head start. Otherwise the phone is notified immediately or after 3 seconds if the watcher is unavailable.
- For commands over 300 quoted bytes use the iPhone or paired Watch. Over 8192 bytes the helper refuses the request. It never approves truncated text.
- The first signed decision wins. A phone or Watch response closes the Mac prompt. A network failure, timeout or invalid signature never grants permission.
- The relay can see commands and withhold requests. It cannot create a valid approval with its access tokens. Review commands carefully. Approving a script path does not fix its contents.

## Provisioning

Nix builds the client from client/ and embeds its path in /etc/sudo-approve. On the Mac the launchd service org.nixos.sudo-approve-mac runs the same client's watch command with the LocalAuthentication box. The client uses the installed app's existing hostname. No ntfy service is involved.

Create a root-owned /etc/approve directory. Keep all secrets out of git, Nix, arguments and logs.

| File | Where | Format |
| --- | --- | --- |
| host-token | Both hosts and relay state | Separate 32-byte random token in lowercase hex, mode 0600 |
| phone.pub | Both hosts | Verified phone P-256 public key, uncompressed X9.63 in base64 |
| watch.pub | Both hosts and relay state, optional | Verified Watch P-256 public key in the same format. Read directly from the paired Watch. Remove this pin on both hosts to revoke Watch access. |
| mac.pub | Both hosts and relay state | Mac Ed25519 public key in base64 |
| mac.seed | Mac only | Ed25519 seed, root only, mode 0600 |

Run the built client with keygen as root on the Mac once to create mac.seed and mac.pub. It refuses to overwrite either file. Verify public keys out of band before pinning them. When replacing a device update its pin on both hosts. The phone pairing token belongs only on the phone and relay.

## Activation

Keep a root session open during first setup. Test agent approval and ordinary password sudo before closing it.

- Linux uses nix/linux/default.nix. Run just linux in nix/. On first install, run sudo ./install CONF from this directory. CONF is a protected directory containing the three Linux files above. Remove the temporary copies after installation. The installer adds PAM rules to the existing /etc/pam.d/sudo and disables sudo credential caching. Running it with --uninstall removes the PAM rules and sudoers entry, leaving /etc/approve intact.
- macOS uses nix-darwin/darwin/default.nix. Run just run in nix-darwin/ after provisioning. pam_sudo_approve.c supplies sudo's arguments to the helper because macOS lacks pam_exec and /proc. The module builds against the OpenPAM headers without linking a second libpam. See /var/log/sudo-approve-mac.log for watcher errors.
- Linux stops on agent denial without counting a password failure. On macOS a denied request falls through to the normal password prompt, which cannot complete without an interactive terminal.

Run go test -race ./... and go vet ./... in client/. The tests use temporary signing keys and an in-memory HTTP transport.
