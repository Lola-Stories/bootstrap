---
title: One-Shot Co-Founder Bootstrap Upgrade
type: plan
status: completed
date: 2026-05-20
summary: Upgrade Lola-Stories/bootstrap so a co-founder runs one curl-bash command and ends up with a machine that can immediately run trello doctor and (after Infisical login) pnpm dev. Adds printing-press CLIs, Colima ensure-running, lola-stories clone, and pnpm install + prisma generate to the existing bootstrap flow. One PR.
tags: [bootstrap, infra, printing-press, trello, dx, onboarding]
projects: [lola-stories]
---

> **Correction (2026-05-22):** This spec originally assumed a monorepo `Lola-Stories/printing-press-library`. Reality: the printing-press generator produces one git repo per CLI. The repo was created and renamed to `Lola-Stories/trello-pp-cli` (private); future printed CLIs each get their own `Lola-Stories/<name>-pp-cli` repo. The sections below have been updated to per-CLI. Executed as `Lola-Stories/bootstrap#1`.

## Goal

`Lola-Stories/bootstrap` today gets a fresh Mac to "Brewfile installed, ~/.zshrc symlinked, gh authed, Claude Code installed", then hands over to a manual next-steps list. That list has grown to four steps and one of them (the Prisma client) silently breaks tsc on a fresh lola-stories `main` checkout. After this change, a single `curl | bash` run leaves the machine in a state where:

1. `trello doctor` works (after `infisical login`)
2. `apps/api` typechecks cleanly (`prisma generate` already done)
3. Docker is running (Colima up)
4. `lola-stories` is cloned with its deps installed
5. Only two manual steps remain: `infisical login` (interactive auth, can't be embedded) and `infisical run --env=dev -- pnpm dev` (the first dev run)

The boundary between "machine ready" (the script) and "first dev run" (one manual command) is deliberate, not a TODO: anything that needs Infisical secrets at the moment it runs cannot be silently embedded in an unattended bootstrap.

## Architecture

Three repos involved.

| Repo                                                                        | Status                 | Change                                                                                                                                                         |
| --------------------------------------------------------------------------- | ---------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Lola-Stories/bootstrap` (public)                                           | Exists                 | One PR adds 4 sections to `install.sh`, adds `brew "go"` to `Brewfile`, adds `alias trello=...` to `zshrc`, updates the "Next steps" footer.                   |
| `Lola-Stories/trello-pp-cli` (private, per-CLI) | **New repo (created)** | Each generated CLI is its own repo named `<name>-pp-cli`, seeded from the local `~/printing-press/library/<name>/` repo. The trello CLI was created and the repo renamed to `trello-pp-cli`. |
| `Lola-Stories/lola-stories` (private)                                       | Exists                 | No change required. Bootstrap clones it and runs idempotent setup commands inside.                                                                             |

Marlin's personal `~/software-dev/dotfiles` repo stays untouched. The `alias trello` line committed there today (`zsh_aliases`) is harmless duplication that keeps dotfiles self-sufficient for any machine where it gets installed without bootstrap.

## Components

### 1. `Brewfile`: add Go

In the "Languages & runtimes" section:

```ruby
brew "go"
```

Reason: needed by the printing-press generator install and by `go build` of the CLIs. Everything else (colima, docker, pnpm, node, etc.) is already present.

### 2. `install.sh`: new sections in order

The script's existing flow is: Xcode CLT → Homebrew → Brewfile → ~/.zshrc → gitconfig → SSH key → gh auth → Claude Code → Done. The new sections slot in at deliberate positions because each has a precondition.

#### 2a. Colima up (insert after Brewfile)

```bash
# ── Colima: ensure Docker daemon is running ──────────────────
# colima is in the Brewfile but not started by default. Every later step
# that depends on Docker (postgres/redis containers, future docker compose)
# needs this. Idempotent: colima status returns 0 only when running.
say "Starting Colima (Docker daemon)"
if ! colima status >/dev/null 2>&1; then
  colima start
fi
ok "Colima running"
```

#### 2b. Printing-Press CLIs (insert after Claude Code, before Done)

Position rationale: must come after gh auth (line ~165) so the SSH clone of the private `Lola-Stories/printing-press-library` succeeds on the first try.

```bash
# ── Printing-Press CLIs ──────────────────────────────────────
# Generated Go CLIs we use for everyday ops (Trello today; more later).
# Library lives in the Lola-Stories org so both co-founders share patches.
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

# (c) and (d) Per-CLI repos: each printed CLI lives in its own Lola-Stories repo.
# Clone and build each CLI from its own git repo into ~/printing-press/library/<cli>/.
for cli in trello; do
  dest="$HOME/printing-press/library/$cli"
  [[ -d "$dest/.git" ]] || git clone "git@github.com:Lola-Stories/${cli}-pp-cli.git" "$dest"
  ( cd "$dest" && go build -o "${cli}-pp-cli" "./cmd/${cli}-pp-cli" )
  ok "Built ${cli}-pp-cli"
done
```

The `for cli in trello` loop is the extension point: add a future CLI slug here and create the corresponding `Lola-Stories/<slug>-pp-cli` repo. Each CLI is its own repo, not a subdirectory of a shared library.

#### 2c. Clone lola-stories (insert after Printing-Press CLIs)

```bash
# ── lola-stories monorepo ───────────────────────────────────
LOLA_DIR="$HOME/software-dev/lola-stories"
if [[ ! -d "$LOLA_DIR/.git" ]]; then
  say "Cloning lola-stories"
  gh repo clone Lola-Stories/lola-stories "$LOLA_DIR"
fi
ok "lola-stories cloned"
```

#### 2d. pnpm install + prisma generate (insert after lola-stories clone)

```bash
# ── lola-stories: deps + Prisma client ──────────────────────
# Both of these are schema/lockfile-driven and need no Infisical secrets,
# so they are safe in an unattended bootstrap. They also defuse a known
# DX papercut: a fresh main checkout's apps/api tsc fails on `description`
# until Prisma client is regenerated.
say "Installing pnpm workspace deps"
(cd "$LOLA_DIR" && pnpm install --frozen-lockfile)

say "Generating Prisma client"
(cd "$LOLA_DIR/apps/api" && pnpm prisma generate)
ok "lola-stories ready for dev"
```

### 3. `zshrc`: shared trello alias

Add to the bootstrap's `zshrc` (which is symlinked to `~/.zshrc` for anyone who runs bootstrap, e.g. Leon):

```bash
# Lola Stories printing-press CLIs: creds injected from Infisical Dotfiles
alias trello='infisical run --projectId=9af620f0-be34-4a82-859b-0026306eea64 --env=dev -- ~/printing-press/library/trello/trello-pp-cli'
```

Marlin's personal dotfiles already has this same line in `zsh_aliases`. That copy stays; on his machine, `~/.zshrc` is a copy of dotfiles' `zshrc` (not the bootstrap symlink), so the dotfiles version is what is actually loaded. Leon, who runs only bootstrap, gets the alias via the bootstrap-symlinked `~/.zshrc`. No conflict; the duplication is the price of two co-existing layers and is intentional.

### 4. "Next steps" footer rewrite

```
  Next steps:
    1.  Open 1Password → sign in to your Lola Stories account.
    2.  Open Slack, Notion, Discord, Cursor, Claude Code → sign in.
    3.  Authenticate Infisical (self-hosted, see Marlin for membership):
          infisical login --domain https://infisical.lumitra.co
    4.  Restart your terminal so ~/.zshrc takes effect.
    5.  Verify the Trello CLI:
          trello doctor
    6.  First lola-stories dev run:
          cd ~/software-dev/lola-stories
          infisical run --env=dev -- pnpm dev
```

Six steps instead of the original five, but step 5 is a one-line smoke test and step 6 collapses two old steps ("clone repo", "run dev") into one because the script now handles the clone.

## Migration (one-time, before the PR can land usefully)

The new install.sh references per-CLI repos in the Lola-Stories org. Order:

1. Create an empty private repo `Lola-Stories/trello-pp-cli` on GitHub (bare, no auto-init). The repo was originally created as `printing-press-library` then renamed to `trello-pp-cli` to reflect the per-CLI model. No `upstream` monorepo-mirror remote is needed because each CLI repo is self-contained.
2. From local `~/printing-press/library/trello/`:
   ```bash
   git remote add origin git@github.com:Lola-Stories/trello-pp-cli.git
   git push -u origin master
   ```
   All commits travel. Branch is `master` to match upstream printing-press-library convention.
3. Clone bootstrap repo if not present: `gh repo clone Lola-Stories/bootstrap ~/software-dev/bootstrap`.
4. Branch + PR the four file edits (Brewfile, install.sh, zshrc, README if it documents the next-steps list separately).
5. Dry-run on Marlin's machine: rerun the new install.sh. Every new section's idempotency check (`command -v`, `[[ -d ... ]]`, `colima status`) makes it a no-op. Confirm the only output is the `ok` lines, no errors.
6. Merge.
7. Leon (or any future co-founder) runs the one-command curl-bash. `trello doctor` works after `infisical login`. `pnpm dev` works after `infisical run --env=dev -- pnpm dev`.

## Sequencing rationale

Order in `install.sh` matters because each new section has a precondition the script must already have satisfied.

| New section                    | Must come after          | Why                                                            |
| ------------------------------ | ------------------------ | -------------------------------------------------------------- |
| Colima up                      | Brewfile                 | `colima` binary installed by Brewfile                          |
| Printing-Press CLIs            | gh auth + SSH key upload | Private `Lola-Stories/<cli>-pp-cli` clone needs auth           |
| Clone lola-stories             | gh auth                  | Private repo                                                   |
| pnpm install + prisma generate | Clone lola-stories       | Operates inside the cloned tree                                |

Colima is placed early (after Brewfile) rather than alongside lola-stories because more future steps will probably depend on a running daemon, and keeping daemon-start as a foundational early step matches how the rest of the foundational stack (Brewfile, gh, SSH) is structured.

## Idempotency

Every new section is a no-op on a machine that already has it:

- `command -v printing-press`: skip `go install` if already on PATH
- `[[ ! -d "$X/.git" ]]`: skip clone if repo exists
- `colima status`: skip start if running
- `go build -o ...`: rebuilds (fast, harmless) every run; if the binary is current Go skips the work too
- `pnpm install --frozen-lockfile`: pnpm caches; no-op when deps are up to date
- `pnpm prisma generate`: re-emits generated client; idempotent

This matches the existing bootstrap pattern (`ln -sfn`, the `if [[ ! -f ~/.zshrc.local ]]` guard, etc.).

## Deliberate non-scope

- **`docker compose up -d`** for any local Postgres/Redis container. The lola-stories repo's compose situation hasn't been audited here; that is its own investigation. Listed under "open questions" below.
- **Upstream PRs against `mvanhorn/cli-printing-press`** for the three filed generator-bug issues (#1663/#1664/#1665). Separate work, can defer.
- **`infisical login`** automation. Interactive browser auth; explicit manual step.
- **CI on `Lola-Stories/printing-press-library`.** It is a dev-tool library, not shipped software. Add later only if cadence justifies.
- **Marlin's personal `~/software-dev/dotfiles`.** No changes there; the boundary between "org bootstrap" and "personal layer" is preserved.
- **Other repos auto-clone** (presentations, ERP-suite, etc.). Out of scope for this pass; bootstrap stays focused on what's needed to do daily lola-stories dev.

## Open questions for follow-up (not blocking this design)

1. **Local DB containers.** Does `lola-stories` have a compose file for Postgres@17 / Redis that we should also `docker compose up -d` after the clone? If yes, that's a Phase 2 addition once the bootstrap reliably runs Colima.
2. **First-run smoke test.** Should `trello doctor` run automatically at the end of bootstrap (suppressing failure on a still-unauthed Infisical)? Marginal value vs noise; left manual for now.
3. **Pinned Go version.** `brew "go"` tracks the latest. The printing-press generator requires Go 1.26.3+ per memory. Today's brew Go is well past that, so no immediate issue, but if Homebrew ever ships a too-old version we will need a `brew "go@<version>"` pin.
4. **Marlin's existing `~/.zshrc` shape.** It is a copy of dotfiles' `zshrc`, not a symlink to bootstrap's. Bootstrap's `ln -sfn` would create a symlink that gets clobbered next time Marlin runs dotfiles `install.sh`. Acceptable today (his dotfiles already has the alias in `zsh_aliases`), but worth noting if dotfiles ever needs to be brought into the picture.

## What changes for callers

- **Leon (fresh Mac):** runs `curl | bash`, then `infisical login`, then `cd lola-stories && infisical run --env=dev -- pnpm dev`. From zero to running dev in three commands.
- **Marlin (existing setup):** re-runs the new bootstrap install.sh as a sanity check. Every section is a no-op except possibly `colima start` (if Colima was not already running). Verifies the script works on his machine before Leon hits it.
- **Future printed CLI:** add `<slug>` to the `for cli in trello` line in install.sh and push the source to `$PP_LIB/<slug>/`. Next bootstrap run picks it up.
