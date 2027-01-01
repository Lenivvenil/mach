# Hardware runbook — Mac mini 2018 (Intel, macOS Sequoia)

> Go through this guide **by hand** once when setting up a new machine. The harness is deployed after it, following [DEPLOY.md](../../DEPLOY.md).

## Hardware profile

- Mac mini 2018, Intel i7, 32 GB RAM
- macOS Sequoia 15.7.5 (current version as of April 2026)
- Headless (via Tailscale SSH), keyboard/monitor only for the initial setup

## Why this part is not automated

The steps below require one or more of: GUI dialogs (Full Disk Access), physical access (Recovery Mode, first login), OS-specific secret stores (Keychain), license acceptance (macOS EULA), or interactive authentication (gh auth, Tailscale sign-in). It cannot honestly be automated. Don't try.

## Order of steps

### 1. Basic macOS setup (physical access to the machine)

1. Install / update macOS to Sequoia 15.7.5
2. Create the user `<you>` as admin
3. **System Settings → General → Sharing:**
   - ✓ Remote Login (SSH) → Allow access for: `<you>`
   - ✓ Screen Sharing
4. **System Settings → Network:**
   - Set up Wi-Fi
   - Or Ethernet
5. **System Settings → Privacy & Security → Full Disk Access:**
   - ✓ Terminal.app
   - ✓ sshd (if it asks on the first SSH)

**Check:** from another machine, `ssh <you>@<IP>` works with a password.

### 2. Homebrew (Intel path!)

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

**Important:** on an Intel Mac mini the path will be `/usr/local/bin/brew`, not `/opt/homebrew/bin/brew` (the latter is only for Apple Silicon). Do not mix them.

Add to `~/.zshrc`:
```bash
eval "$(/usr/local/bin/brew shellenv)"
```

### 3. Command Line Tools

```bash
xcode-select --install
```

A GUI dialog. Click "Install". Wait for the installation to finish (5-10 minutes).

Version at the time of writing: **CLT 16.4**.

### 4. Basic CLI utilities

```bash
brew install ripgrep jq starship mise
```

### 5. Node.js via pkg (NOT via brew!)

**Critical.** On an Intel Mac mini, compiling Node.js with brew fails on the z3/llvm dependencies. Use the official `.pkg`:

```bash
# Download the Node 22 LTS pkg from nodejs.org and install it through the GUI
open "https://nodejs.org/dist/latest-v22.x/"
# Choose the .pkg for darwin-x64
```

**Check:** `node -v` returns v22.x.x, `which node` → `/usr/local/bin/node`.

### 6. mise + runtime pinning

```bash
# Activate mise in the shell
echo 'eval "$(mise activate zsh)"' >> ~/.zshrc
source ~/.zshrc

# Pin the global runtimes
mise use -g python@3.13 go@1.24
mise install
```

### 7. uv (Python package manager)

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
```

Check: `uv --version` → `uv 0.11.x` or newer.

### 8. Claude Code (native binary)

```bash
curl -fsSL https://install.claude.ai/claude | sh
# Installed to ~/.local/bin/claude
```

Add to `~/.zshrc`:
```bash
export PATH="$HOME/.local/bin:$PATH"
```

Authentication:
```bash
claude auth login
# Opens a browser or offers a device code flow for headless
```

Use your own Claude account.

### 9. Codex CLI (for `/codex-review`)

```bash
npm i -g @openai/codex
codex login --device-auth
# Shows a URL + code, open in a browser on another machine, sign-in ChatGPT Plus
```

**Important:** plain `codex login` without `--device-auth` will not get through the OAuth flow over SSH.

Create `~/.codex/config.toml`:
```bash
mkdir -p ~/.codex
cat > ~/.codex/config.toml <<'EOF'
model = "gpt-5.5"

[auth]
preferred = "chatgpt"
EOF
```

### 10. GitHub CLI

```bash
brew install gh
gh auth login
# → GitHub.com → HTTPS → Login with browser → code → paste
```

I recommend setting up a PAT with minimal scope and storing it in Keychain:
```bash
# PAT scope: repo, read:org, workflow
security add-generic-password -a "$USER" -s gh_pat -w <TOKEN>
```

### 11. Secrets: age + sops + Keychain

```bash
brew install age sops
```

Generate an age key:
```bash
mkdir -p ~/.config/sops/age
age-keygen -o ~/.config/sops/age/keys.txt
chmod 600 ~/.config/sops/age/keys.txt
```

**Important:** back up the whole key file in a password manager. It holds the private key, and without it encrypted `.env.sops.json` files cannot be decrypted.

In `~/.zshrc`:
```bash
export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"
```

This is **mandatory**: the sops reader built into mise does not know the default macOS path.

### 12. Tailscale (system daemon, not App Store)

The App Store version of Tailscale is not suitable for headless pre-login startup. You need the system daemon version:

```bash
brew install tailscale
sudo tailscale install-system-daemon
sudo tailscale up
# → a URL opens for sign-in, authorise
```

Check: `tailscale ip -4` returns an IP of the form `100.x.x.x`.

### 13. Screen Sharing (optional VNC on local)

On Monterey+ enabling it through System Settings requires a GUI click. If you are already on SSH headless:

```bash
sudo /System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart \
    -activate -configure -access -on \
    -configure -allowAccessFor -specifiedUsers \
    -configure -users "$USER" -privs -all \
    -restart -agent -menu
```

Connecting from another machine on local: `open vnc://<local-ip>`.

### 14. Power management (always on)

```bash
# Disable sleep
sudo pmset -a sleep 0 displaysleep 10

# Automatic restart after power loss
sudo pmset -a autorestart 1

# Wake on LAN (for wake from sleep via Tailscale)
sudo pmset -a womp 1
```

### 15. LaunchAgents (tmux, media services)

Create `~/Library/LaunchAgents/local.tmux-main.plist`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>local.tmux-main</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/local/bin/tmux</string>
        <string>new-session</string>
        <string>-d</string>
        <string>-s</string><string>main</string>
    </array>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><false/>
</dict>
</plist>
```

```bash
launchctl load ~/Library/LaunchAgents/local.tmux-main.plist
```

Same for Plex, Transmission, caffeinate: see the existing configuration in `mini-health.sh`.

### 16. Ghostty terminal + terminfo

If you work through Ghostty:
```bash
# On the local machine (Mac) terminfo is already there
# On the remote mini, push terminfo over:
infocmp -x | ssh mini tic -x -
```

Without this, `nano` and other ncurses utilities on the mini will crash with "xterm-ghostty: unknown terminal type".

**Known gotcha:** Ghostty + SSH paste breaks multiline backslash continuations (turns them into a literal `\n`). Workaround: for long commands use a heredoc or `vim :set paste`.

### 17. Firewall for Plex (if you need a media server)

```bash
sudo /usr/libexec/ApplicationFirewall/socketfilterfw \
    --add "/Applications/Plex Media Server.app"
sudo /usr/libexec/ApplicationFirewall/socketfilterfw \
    --unblockapp "/Applications/Plex Media Server.app"
```

### 18. Checking the environment

```bash
# All of them must return the installed version
brew --version
node --version
python --version  # via mise
go version
uv --version
claude --version
codex --version
gh --version
tailscale version
age --version
sops --version
jq --version
rg --version
```

### 19. SSH connection stability (keepalive)

SSH connections drop during long advisor calls (30–90s silent) when the client has no keepalive configured. Apply on both sides.

**On the mini (server-side) — `/etc/ssh/sshd_config`:**

Add or update (do not append a duplicate) the following lines:
```
ClientAliveInterval 60
ClientAliveCountMax 3
```

Restart sshd:
```bash
sudo launchctl kickstart -k system/com.openssh.sshd
```

Verify effective config (first-match wins; checks include files):
```bash
sudo sshd -T | grep -i clientalive
# Expected: clientaliveinterval 60 / clientalivecountmax 3
# Total detection window: 3 minutes
```

**On the MacBook (client-side) — `~/.ssh/config`:**

Add or update the `Host mini` block (do not append a duplicate block):
```
Host mini
  ServerAliveInterval 60
  ServerAliveCountMax 3
```

**Check via preflight:** `mini-preflight.sh` checks that `ClientAliveInterval` is present in the sshd config and shows `✓` if everything is right.

### 20. Deploy the harness

After all the previous steps have been completed successfully, deploy the harness in the project you need, following [DEPLOY.md](../../DEPLOY.md):
```bash
cd ~/projects/mach
setup/harness assess --project ~/projects/<project>
setup/harness apply --project ~/projects/<project>
```

## Known sharp edges

**Keychain lock on SSH login.** After every `ssh <you>@mini` the Keychain is not unlocked automatically. You need:
```bash
security unlock-keychain ~/Library/Keychains/login.keychain-db
```
Once per SSH session. Built into `mini-preflight`.

**Heredoc truncation via Ghostty+SSH.** For files > 100 lines use `vim :set paste` instead of a heredoc when editing files on the mini over SSH. A heredoc in bash_tool from Claude Code works: truncation happens only on an interactive SSH paste.

**A macOS major upgrade over SSH is blocked by GUI dialogs.** Unrelated apps (Transmission "Donate" popup, Zoom update) can block the reboot. Before the upgrade, close all GUI apps by hand via `osascript`, and keep a second SSH window open in case the first one dies.

**Homebrew for Node.js on Intel.** Do NOT install Node via brew on an Intel Mac mini. The z3/llvm dependencies take hours to compile and often fail. Use only the `.pkg` from nodejs.org.

## Migration to Linux (future)

When you move to Linux, this runbook **does not apply**. Instead of it: `linux-<distro>.md` (TBD). Component equivalents:

| macOS | Linux |
|---|---|
| Homebrew | apt / pacman / dnf |
| LaunchAgents | systemd user units |
| Keychain | libsecret / gnome-keyring |
| `pmset` | systemd-logind |
| Tailscale daemon | systemd service |
| `security` CLI | `secret-tool` |

The harness (the plugin and `setup/harness`) stays unchanged: the machine layer checks its items itself, for apt and brew.
