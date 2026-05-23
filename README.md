# Lola Stories — Bootstrap

One-command setup for a new co-founder Mac.

## Run it

On a fresh macOS machine, paste this into Terminal:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Lola-Stories/bootstrap/main/install.sh)"
```

The script prompts for your name, email, and GitHub username at the start, then runs unattended for ~25 minutes. macOS will ask for your admin password once or twice (Xcode Command Line Tools, Homebrew casks).

## What it installs

- **Homebrew** + the [Brewfile](./Brewfile): core CLIs (git, gh, jq, ripgrep, tmux), runtimes (node, nvm, pnpm, python, uv, **go**), containers (colima, docker, docker-compose), Postgres 17, Redis, Infisical CLI
- **Apps:** Cursor, VS Code, Claude desktop, Chrome, 1Password, Raycast, Slack, Notion, Obsidian, Discord, ChatGPT, Bruno, DBeaver, ngrok
- **Shell:** zsh + starship prompt + autosuggestions/syntax-highlighting plugins, sane defaults from [zshrc](./zshrc)
- **Git:** [gitconfig.template](./gitconfig.template) filled with your name/email
- **SSH:** ed25519 key generated and uploaded to GitHub via `gh ssh-key add`
- **Claude Code:** installed via official one-liner
- **Colima started:** after Homebrew the script runs `colima start` if the Docker VM is not already running, so Docker is ready without a manual step
- **Printing-Press CLIs:** installs the `printing-press` generator binary, clones `mvanhorn/cli-printing-press` to `~/software-dev/cli-printing-press`, then for each CLI (today: `trello`) clones the private `Lola-Stories/<cli>-pp-cli` repo into `~/printing-press/library/<cli>` and builds the binary with `go build`
- **lola-stories monorepo:** clones `Lola-Stories/lola-stories` to `~/software-dev/lola-stories`, runs `pnpm install --frozen-lockfile`, and generates the Prisma client in `apps/api` (no secrets needed, defuses the fresh-checkout `tsc` failure)
- **`trello` alias:** added to [zshrc](./zshrc) so `trello doctor` and friends work from any directory after a terminal restart and `infisical login`

## Printing-Press CLIs

The `trello` alias wraps the built binary with Infisical secret injection:

```bash
trello doctor     # verify Trello credentials
trello hydrate    # pull cards into local state
```

Both commands work from anywhere once you have run `infisical login`. The generator and upstream source live at [mvanhorn/cli-printing-press](https://github.com/mvanhorn/cli-printing-press).

## What lands on disk

| Path | What it is |
|------|------------|
| `~/.zshrc` | symlink to `bootstrap/zshrc` |
| `~/.gitconfig` | rendered from `gitconfig.template` |
| `~/.ssh/id_ed25519` | ed25519 key (also uploaded to GitHub) |
| `~/go/bin/printing-press` | printing-press generator binary |
| `~/software-dev/cli-printing-press` | generator source clone |
| `~/printing-press/library/trello/trello-pp-cli` | built Trello CLI binary |
| `~/software-dev/lola-stories` | lola-stories monorepo clone |

## What's still manual

The script can't autonomously sign you into stuff. At the end it prints a checklist matching what to do in order:

1. Open 1Password and sign in to your Lola Stories account
2. Open Slack, Notion, Discord, Cursor, Claude Code and sign in
3. Authenticate Infisical (self-hosted, ask Marlin for membership): `infisical login --domain https://infisical.lumitra.co`
4. Restart your terminal so `~/.zshrc` takes effect
5. Verify the Trello CLI: `trello doctor`
6. First lola-stories dev run: `cd ~/software-dev/lola-stories && infisical run --env=dev -- pnpm dev`

## Re-running

The script is idempotent. Re-running upgrades brews, leaves existing SSH keys alone, skips already-cloned repos, and rebuilds CLI binaries in place. Safe to run again after edits.
