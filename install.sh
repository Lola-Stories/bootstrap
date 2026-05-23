#!/usr/bin/env bash
# ============================================================
#  Lola Stories — Co-founder Bootstrap
#  Usage:
#    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Lola-Stories/bootstrap/main/install.sh)"
# ============================================================
set -euo pipefail

# ── Pretty output ────────────────────────────────────────────
say()   { printf "\033[1;34m▶\033[0m %s\n" "$*"; }
ok()    { printf "\033[1;32m✓\033[0m %s\n" "$*"; }
warn()  { printf "\033[1;33m!\033[0m %s\n" "$*"; }
fail()  { printf "\033[1;31m✗\033[0m %s\n" "$*" >&2; exit 1; }

# ── Sanity ───────────────────────────────────────────────────
[[ "$(uname -s)" == "Darwin" ]] || fail "This script is macOS-only."
[[ $EUID -ne 0 ]] || fail "Don't run this with sudo. Run as your normal user — Homebrew refuses root."

# Homebrew needs the user to be a macOS Administrator (so it can sudo to
# chown /opt/homebrew). Standard users can't install — fail fast with a
# clear message instead of letting them sit through the Xcode CLT download
# only to hit Homebrew's "Need sudo access" error.
if ! dseditgroup -o checkmember -m "$USER" admin >/dev/null 2>&1; then
  fail "Your macOS user '$USER' is not an Administrator.
    Homebrew can't install without admin rights.

    Fix: System Settings → Users & Groups → click (i) next to '$USER' →
    enable 'Allow this user to administer this computer'.
    You'll need an existing admin account's password.
    Log out and back in, then re-run this script."
fi

# ── Xcode Command Line Tools ─────────────────────────────────
# On a fresh Mac /usr/bin/git is just a stub that triggers a GUI dialog
# the first time it's invoked. We can't rely on `command -v git` — we
# must check `xcode-select -p` for the real install. Do this BEFORE
# anything else so the rest of the script can assume git/curl/etc. work.
ensure_xcode_clt() {
  if xcode-select -p >/dev/null 2>&1; then
    return 0
  fi
  say "Installing Xcode Command Line Tools"
  echo "    A macOS dialog will appear — click 'Install' and accept the license."
  echo "    The download takes 5–15 minutes depending on your connection."
  xcode-select --install 2>/dev/null || true
  # Wait until the install actually completes. The dialog is async.
  until xcode-select -p >/dev/null 2>&1; do
    sleep 10
    echo -n "."
  done
  echo
  ok "Xcode Command Line Tools installed"
}
ensure_xcode_clt

# ── Locate the repo ──────────────────────────────────────────
# When piped from curl, $0 is "bash" — clone the repo so we have
# the Brewfile / zshrc / gitconfig.template alongside us.
REPO_URL="https://github.com/Lola-Stories/bootstrap.git"
REPO_DIR="$HOME/.lola-bootstrap"

if [[ -f "${BASH_SOURCE[0]:-}" && -f "$(dirname "${BASH_SOURCE[0]}")/Brewfile" ]]; then
  BOOTSTRAP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
else
  say "Cloning bootstrap repo to $REPO_DIR"
  if [[ -d "$REPO_DIR/.git" ]]; then
    git -C "$REPO_DIR" pull --ff-only || warn "git pull failed, using existing checkout"
  else
    git clone --depth 1 "$REPO_URL" "$REPO_DIR"
  fi
  BOOTSTRAP_DIR="$REPO_DIR"
fi

# ── Banner ───────────────────────────────────────────────────
cat <<'BANNER'

  ╭──────────────────────────────────────────╮
  │   Lola Stories — Co-founder Bootstrap    │
  │   This will take 15–30 minutes.          │
  ╰──────────────────────────────────────────╯

BANNER

# ── Prompt for identity ──────────────────────────────────────
say "Tell me about you (used for git config + SSH key)"
read -rp "  Full name (e.g. Ada Lovelace): " FULL_NAME
read -rp "  Email (the one tied to your GitHub account): " EMAIL
read -rp "  GitHub username: " GH_USER
[[ -z "$FULL_NAME" || -z "$EMAIL" || -z "$GH_USER" ]] && fail "All three fields are required."

# ── Prime sudo (required for Homebrew + casks) ───────────────
# Homebrew's NONINTERACTIVE=1 mode requires sudo to be already cached
# (it runs `sudo -n -v` and aborts with a misleading "needs to be an
# Administrator" error otherwise). Prompting once here also avoids a
# dozen sudo prompts later when casks install into /Applications.
say "Authorize sudo for the rest of the install"
echo "    Enter your macOS password (the one you use to log in)."
sudo -v
# Keep sudo alive for the duration of the script. The background loop
# refreshes the timestamp every minute and exits when this script does.
( while true; do sudo -n true; sleep 60; kill -0 "$$" 2>/dev/null || exit; done ) 2>/dev/null &
SUDO_KEEPALIVE_PID=$!
trap 'kill $SUDO_KEEPALIVE_PID 2>/dev/null || true' EXIT

# ── Homebrew ─────────────────────────────────────────────────
if ! command -v brew >/dev/null 2>&1; then
  say "Installing Homebrew (non-interactive — sudo is already primed)"
  NONINTERACTIVE=1 /bin/bash -c \
    "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

# Prime brew env for this script
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi
ok "Homebrew ready ($(brew --prefix))"

# ── Brewfile ─────────────────────────────────────────────────
say "Installing CLIs and apps from Brewfile (this is the long step)"
brew bundle install --file="$BOOTSTRAP_DIR/Brewfile" || warn "Some packages may have failed — review output above."
ok "Brewfile complete"

# ── Colima: ensure Docker daemon is running ──────────────────
# colima is in the Brewfile but is not started by default. Every later
# step that depends on Docker needs it. Idempotent: colima status
# returns 0 only when the VM is already running.
say "Starting Colima (Docker daemon)"
if ! colima status >/dev/null 2>&1; then
  colima start
fi
ok "Colima running"

# ── zshrc ────────────────────────────────────────────────────
say "Linking ~/.zshrc"
if [[ -f "$HOME/.zshrc" && ! -L "$HOME/.zshrc" ]]; then
  cp "$HOME/.zshrc" "$HOME/.zshrc.backup.$(date +%s)"
  warn "Backed up existing ~/.zshrc"
fi
ln -sfn "$BOOTSTRAP_DIR/zshrc" "$HOME/.zshrc"

if [[ ! -f "$HOME/.zshrc.local" ]]; then
  cat > "$HOME/.zshrc.local" <<'EOF'
# Local overrides — not tracked in git.
# Put personal tokens, machine-specific PATH additions, secret env vars here.
# export NPM_TOKEN=...
EOF
  ok "Created ~/.zshrc.local stub"
fi

# ── gitconfig ────────────────────────────────────────────────
say "Writing ~/.gitconfig"
sed -e "s|__FULL_NAME__|${FULL_NAME}|" \
    -e "s|__EMAIL__|${EMAIL}|" \
    "$BOOTSTRAP_DIR/gitconfig.template" > "$HOME/.gitconfig"
ok "Git configured for ${FULL_NAME} <${EMAIL}>"

# ── SSH key ──────────────────────────────────────────────────
SSH_KEY="$HOME/.ssh/id_ed25519"
if [[ ! -f "$SSH_KEY" ]]; then
  say "Generating SSH key (ed25519)"
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  ssh-keygen -t ed25519 -C "$EMAIL" -f "$SSH_KEY" -N ""
  eval "$(ssh-agent -s)" >/dev/null
  ssh-add --apple-use-keychain "$SSH_KEY" 2>/dev/null || ssh-add "$SSH_KEY"
  ok "SSH key generated at $SSH_KEY"
else
  ok "SSH key already exists at $SSH_KEY"
fi

# ── GitHub auth + key upload ─────────────────────────────────
if ! gh auth status >/dev/null 2>&1; then
  say "Authenticating gh (a browser window will open)"
  gh auth login --hostname github.com --git-protocol ssh --web
fi
if ! gh ssh-key list 2>/dev/null | grep -q "$(awk '{print $2}' "$SSH_KEY.pub")"; then
  gh ssh-key add "$SSH_KEY.pub" --title "$(scutil --get ComputerName 2>/dev/null || hostname)" || warn "Could not upload SSH key — add it manually at https://github.com/settings/keys"
fi
ok "GitHub authenticated as $(gh api user --jq .login 2>/dev/null || echo '?')"

# ── Claude Code ──────────────────────────────────────────────
if ! command -v claude >/dev/null 2>&1; then
  say "Installing Claude Code"
  curl -fsSL https://claude.ai/install.sh | bash || warn "Claude Code install failed — install manually from claude.com/download"
fi
command -v claude >/dev/null 2>&1 && ok "Claude Code installed"

# ── Printing-Press CLIs ──────────────────────────────────────
# Generated Go CLIs for everyday ops (Trello today; more later). The
# printing-press generator produces one git repo per CLI, each a private
# Lola-Stories repo named <cli>-pp-cli. Runs after gh auth so the private
# clones succeed first try.
say "Setting up printing-press CLIs"

# (a) Generator binary (idempotent: go install rebuilds if newer)
if ! command -v printing-press >/dev/null 2>&1; then
  go install github.com/mvanhorn/cli-printing-press/v4/cmd/printing-press@latest
fi

# (b) Generator source clone (for the /printing-press skill family)
CLI_PP_DIR="$HOME/software-dev/cli-printing-press"
if [[ ! -d "$CLI_PP_DIR/.git" ]]; then
  git clone git@github.com:mvanhorn/cli-printing-press.git "$CLI_PP_DIR"
fi

# (c) Clone + build the CLIs we use. Each lands in
#     ~/printing-press/library/<cli>. Extend the list as we add more.
mkdir -p "$HOME/printing-press/library"
for cli in trello; do
  dest="$HOME/printing-press/library/$cli"
  if [[ ! -d "$dest/.git" ]]; then
    git clone "git@github.com:Lola-Stories/${cli}-pp-cli.git" "$dest"
  fi
  ( cd "$dest" && go build -o "${cli}-pp-cli" "./cmd/${cli}-pp-cli" )
  ok "Built ${cli}-pp-cli"
done

# ── lola-stories monorepo ────────────────────────────────────
LOLA_DIR="$HOME/software-dev/lola-stories"
if [[ ! -d "$LOLA_DIR/.git" ]]; then
  say "Cloning lola-stories"
  gh repo clone Lola-Stories/lola-stories "$LOLA_DIR"
fi
ok "lola-stories cloned"

# ── lola-stories: deps + Prisma client ───────────────────────
# Both are schema/lockfile-driven and need no Infisical secrets, so they
# are safe in an unattended bootstrap. They also defuse a DX papercut:
# a fresh checkout's apps/api tsc fails until the Prisma client exists.
say "Installing pnpm workspace deps"
( cd "$LOLA_DIR" && pnpm install --frozen-lockfile )

say "Generating Prisma client"
( cd "$LOLA_DIR/apps/api" && pnpm prisma generate )
ok "lola-stories ready for dev"

# ── Done ─────────────────────────────────────────────────────
cat <<EOF

  ╭──────────────────────────────────────────╮
  │   Bootstrap complete                     │
  ╰──────────────────────────────────────────╯

  Next steps:
    1.  Open 1Password → sign in to your Lola Stories account.
    2.  Open Slack, Notion, Discord, Cursor, Claude Code → sign in.
    3.  Authenticate Infisical (self-hosted, ask Marlin for membership):
          infisical login --domain https://infisical.lumitra.co
    4.  Restart your terminal so ~/.zshrc takes effect.
    5.  Verify the Trello CLI:
          trello doctor
    6.  First lola-stories dev run:
          cd ~/software-dev/lola-stories
          infisical run --env=dev -- pnpm dev

EOF
