# One-Shot Co-Founder Bootstrap Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Upgrade `Lola-Stories/bootstrap` so one `curl | bash` leaves a co-founder's Mac able to run `trello doctor` and (after `infisical login`) `pnpm dev`.

**Architecture:** A new private monorepo `Lola-Stories/printing-press-library` (seeded from the existing local `~/printing-press/library/`, 7 commits) holds the generated CLIs. `Lola-Stories/bootstrap` gets one PR adding four `install.sh` sections (Colima up, Printing-Press CLIs, clone lola-stories, pnpm install + prisma generate), a Brewfile `go` entry, a `zshrc` alias, and a rewritten "Next steps" footer.

**Tech Stack:** Bash, Homebrew/Brewfile, Go, `gh` CLI, git, pnpm, Prisma, Colima.

**Spec:** `docs/superpowers/specs/2026-05-20-bootstrap-one-shot-design.md`

**Verification note:** bootstrap shell scripts have no unit-test harness. Verification per task is `bash -n` (syntax) plus reasoning about the idempotency guard. The real integration test is Task 10 (dry-run on an already-set-up machine: every section must be a no-op) and the acceptance test is a genuine fresh Mac (out of scope to run here).

---

> **EXECUTED 2026-05-22.** Correction applied during execution: per-CLI repos, not a monorepo. The repo is `Lola-Stories/trello-pp-cli` (private); Task 5's clone step clones `Lola-Stories/<cli>-pp-cli` into `~/printing-press/library/<cli>`. Shipped as PR `Lola-Stories/bootstrap#1`.

## File map

| File                              | Repo                                      | Responsibility                                     |
| --------------------------------- | ----------------------------------------- | -------------------------------------------------- |
| `~/printing-press/library/` (git) | new `Lola-Stories/printing-press-library` | Source of truth for generated CLIs + local patches |
| `Brewfile`                        | `Lola-Stories/bootstrap`                  | Add `go` toolchain                                 |
| `install.sh`                      | `Lola-Stories/bootstrap`                  | 4 new idempotent sections + footer rewrite         |
| `zshrc`                           | `Lola-Stories/bootstrap`                  | `trello` alias for co-founders                     |

---

## Task 1: Create and seed `Lola-Stories/printing-press-library`

This creates a real private repo in the org and pushes 7 commits. It is a prerequisite for the bootstrap clone step to work.

**Files:** git/gh operations on `~/printing-press/library/` (no file edits).

- [ ] **Step 1: Verify the local library is in the expected state**

Run:

```bash
cd ~/printing-press/library && git status --short && git branch --show-current && git log --oneline -8
```

Expected: empty `git status --short` (clean tree), branch `master`, and the log ending with `679eb9a fix(config): reject implausible TRELLO_BASE_URL ...` (7 commits total, oldest `dbc5fdc`). If the tree is dirty, stop and resolve before continuing.

- [ ] **Step 2: Confirm the remote does not already exist**

Run:

```bash
gh repo view Lola-Stories/printing-press-library 2>&1 | head -1
```

Expected: a "Could not resolve to a Repository" error. If it already exists, skip Step 3 and reconcile manually.

- [ ] **Step 3: Create the empty private repo**

Run:

```bash
gh repo create Lola-Stories/printing-press-library --private \
  --description "Generated CLIs (printing-press) for Lola Stories internal ops"
```

Expected: prints the new repo URL. Do not pass `--source`, `--push`, or `--add-readme` — the repo must be bare so the first push owns history.

- [ ] **Step 4: Wire remotes and push**

Run:

```bash
cd ~/printing-press/library
git remote add origin git@github.com:Lola-Stories/printing-press-library.git
git remote add upstream git@github.com:mvanhorn/printing-press-library.git
git push -u origin master
```

Expected: all 7 commits pushed, `master` tracking `origin/master`.

- [ ] **Step 5: Set the GitHub default branch to `master`**

Run:

```bash
gh repo edit Lola-Stories/printing-press-library --default-branch master
```

Expected: no error.

- [ ] **Step 6: Verify the remote has the history**

Run:

```bash
git ls-remote origin master && gh repo view Lola-Stories/printing-press-library --json visibility,defaultBranchRef --jq '{visibility,branch:.defaultBranchRef.name}'
```

Expected: `git ls-remote` shows the `679eb9a` commit on `refs/heads/master`; the JSON shows `{"visibility":"PRIVATE","branch":"master"}`.

---

## Task 2: Clone bootstrap repo and create the working branch

**Files:** git operations on `~/software-dev/bootstrap`.

- [ ] **Step 1: Clone the bootstrap repo if absent**

Run:

```bash
[ -d ~/software-dev/bootstrap/.git ] || gh repo clone Lola-Stories/bootstrap ~/software-dev/bootstrap
```

Expected: repo present at `~/software-dev/bootstrap`.

- [ ] **Step 2: Sync main and branch**

Run:

```bash
cd ~/software-dev/bootstrap && git checkout main && git pull && git checkout -b feat/one-shot-cofounder-bootstrap
```

Expected: on a fresh branch `feat/one-shot-cofounder-bootstrap` off the latest `main`.

---

## Task 3: Brewfile — add the Go toolchain

**Files:**

- Modify: `~/software-dev/bootstrap/Brewfile`

- [ ] **Step 1: Add `brew "go"` to the Languages & runtimes section**

In `Brewfile`, find the block:

```ruby
# ── Languages & runtimes ────────────────────────────────────
brew "node"
brew "nvm"
```

Insert `brew "go"` as the first entry so the section reads:

```ruby
# ── Languages & runtimes ────────────────────────────────────
brew "go"
brew "node"
brew "nvm"
```

- [ ] **Step 2: Verify**

Run: `cd ~/software-dev/bootstrap && rg -n '^brew "go"$' Brewfile`
Expected: one match.

- [ ] **Step 3: Commit**

```bash
git add Brewfile
git commit -m "chore: add Go toolchain to Brewfile for printing-press CLIs

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Task 4: install.sh — Colima ensure-running section

**Files:**

- Modify: `~/software-dev/bootstrap/install.sh`

- [ ] **Step 1: Insert the Colima section after the Brewfile block**

In `install.sh`, find:

```bash
brew bundle install --file="$BOOTSTRAP_DIR/Brewfile" || warn "Some packages may have failed — review output above."
ok "Brewfile complete"
```

Immediately after `ok "Brewfile complete"`, insert:

```bash

# ── Colima: ensure Docker daemon is running ──────────────────
# colima is in the Brewfile but is not started by default. Every later
# step that depends on Docker needs it. Idempotent: colima status
# returns 0 only when the VM is already running.
say "Starting Colima (Docker daemon)"
if ! colima status >/dev/null 2>&1; then
  colima start
fi
ok "Colima running"
```

- [ ] **Step 2: Syntax check**

Run: `cd ~/software-dev/bootstrap && bash -n install.sh`
Expected: no output, exit 0.

- [ ] **Step 3: Commit**

```bash
git add install.sh
git commit -m "feat(install): start Colima so the Docker daemon is running

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Task 5: install.sh — Printing-Press CLIs section

**Files:**

- Modify: `~/software-dev/bootstrap/install.sh`

- [ ] **Step 1: Insert the Printing-Press CLIs section after the Claude Code block**

In `install.sh`, find:

```bash
command -v claude >/dev/null 2>&1 && ok "Claude Code installed"
```

Immediately after that line, insert:

```bash

# ── Printing-Press CLIs ──────────────────────────────────────
# Generated Go CLIs for everyday ops (Trello today; more later). The
# library lives in the Lola-Stories org so both co-founders share patches.
# Runs after gh auth so the private clone in (c) succeeds first try.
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

# (c) Our printing-press library (private, Lola-Stories org)
PP_LIB="$HOME/printing-press/library"
if [[ ! -d "$PP_LIB/.git" ]]; then
  mkdir -p "$(dirname "$PP_LIB")"
  git clone git@github.com:Lola-Stories/printing-press-library.git "$PP_LIB"
  git -C "$PP_LIB" remote add upstream git@github.com:mvanhorn/printing-press-library.git 2>/dev/null || true
fi

# (d) Build the CLIs we use (idempotent; extend the list as we add more)
for cli in trello; do
  if [[ -d "$PP_LIB/$cli" ]]; then
    ( cd "$PP_LIB/$cli" && go build -o "${cli}-pp-cli" "./cmd/${cli}-pp-cli" )
    ok "Built ${cli}-pp-cli"
  fi
done
```

- [ ] **Step 2: Syntax check**

Run: `cd ~/software-dev/bootstrap && bash -n install.sh`
Expected: no output, exit 0.

- [ ] **Step 3: Commit**

```bash
git add install.sh
git commit -m "feat(install): install printing-press generator + build our CLIs

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Task 6: install.sh — clone lola-stories

**Files:**

- Modify: `~/software-dev/bootstrap/install.sh`

- [ ] **Step 1: Insert the clone section after the Printing-Press CLIs section**

In `install.sh`, find the end of the Printing-Press section (the `done` that closes the `for cli in trello` loop). Immediately after that `done`, insert:

```bash

# ── lola-stories monorepo ────────────────────────────────────
LOLA_DIR="$HOME/software-dev/lola-stories"
if [[ ! -d "$LOLA_DIR/.git" ]]; then
  say "Cloning lola-stories"
  gh repo clone Lola-Stories/lola-stories "$LOLA_DIR"
fi
ok "lola-stories cloned"
```

- [ ] **Step 2: Syntax check**

Run: `cd ~/software-dev/bootstrap && bash -n install.sh`
Expected: no output, exit 0.

- [ ] **Step 3: Commit**

```bash
git add install.sh
git commit -m "feat(install): clone the lola-stories monorepo

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Task 7: install.sh — pnpm install + prisma generate

**Files:**

- Modify: `~/software-dev/bootstrap/install.sh`

This section relies on `$LOLA_DIR` defined in Task 6; it must be inserted directly after the Task 6 block.

- [ ] **Step 1: Insert the deps section after the lola-stories clone section**

In `install.sh`, find:

```bash
ok "lola-stories cloned"
```

Immediately after that line, insert:

```bash

# ── lola-stories: deps + Prisma client ───────────────────────
# Both are schema/lockfile-driven and need no Infisical secrets, so they
# are safe in an unattended bootstrap. They also defuse a DX papercut:
# a fresh checkout's apps/api tsc fails until the Prisma client exists.
say "Installing pnpm workspace deps"
( cd "$LOLA_DIR" && pnpm install --frozen-lockfile )

say "Generating Prisma client"
( cd "$LOLA_DIR/apps/api" && pnpm prisma generate )
ok "lola-stories ready for dev"
```

- [ ] **Step 2: Syntax check**

Run: `cd ~/software-dev/bootstrap && bash -n install.sh`
Expected: no output, exit 0.

- [ ] **Step 3: Commit**

```bash
git add install.sh
git commit -m "feat(install): pnpm install + prisma generate for lola-stories

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Task 8: zshrc — shared trello alias

**Files:**

- Modify: `~/software-dev/bootstrap/zshrc`

- [ ] **Step 1: Append the alias block to the end of `zshrc`**

Append these three lines to the end of `~/software-dev/bootstrap/zshrc` (read the file first to confirm it ends with a newline; add one if missing):

```bash

# Lola Stories printing-press CLIs: creds injected from Infisical Dotfiles
alias trello='infisical run --projectId=9af620f0-be34-4a82-859b-0026306eea64 --env=dev -- ~/printing-press/library/trello/trello-pp-cli'
```

- [ ] **Step 2: Verify**

Run: `cd ~/software-dev/bootstrap && rg -n '^alias trello=' zshrc`
Expected: one match.

- [ ] **Step 3: Commit**

```bash
git add zshrc
git commit -m "feat(zshrc): add trello alias for the printing-press Trello CLI

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Task 9: install.sh — rewrite the "Next steps" footer

**Files:**

- Modify: `~/software-dev/bootstrap/install.sh`

- [ ] **Step 1: Replace the footer heredoc**

In `install.sh`, find the existing footer block:

```bash
# ── Done ─────────────────────────────────────────────────────
cat <<EOF

  ╭──────────────────────────────────────────╮
  │   Bootstrap complete                     │
  ╰──────────────────────────────────────────╯

  Next steps (manual):
    1.  Open 1Password → sign in to your Lola Stories account.
    2.  Open Slack, Notion, Discord, Cursor, Claude Code → sign in.
    3.  Authenticate Infisical (self-hosted, see Marlin):
          infisical login --domain https://infisical.lumitra.co
    4.  Restart your terminal so ~/.zshrc takes effect.
    5.  Clone the lola-stories repo:
          gh repo clone Lola-Stories/lola-stories ~/software-dev/lola-stories

EOF
```

Replace the entire block with:

```bash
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
```

- [ ] **Step 2: Syntax check**

Run: `cd ~/software-dev/bootstrap && bash -n install.sh`
Expected: no output, exit 0.

- [ ] **Step 3: Commit**

```bash
git add install.sh
git commit -m "docs(install): rewrite Next steps footer for the one-shot flow

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>"
```

---

## Task 10: Dry-run verification on the current machine

The machine running this plan already has every prerequisite, so every new section must be a no-op. This is the idempotency integration test.

- [ ] **Step 1: Final full syntax check**

Run: `cd ~/software-dev/bootstrap && bash -n install.sh`
Expected: no output, exit 0.

- [ ] **Step 2: Verify each new section's commands are idempotent no-ops**

Run each and confirm the described result:

```bash
colima status >/dev/null 2>&1 && echo "colima: already running (start would be skipped)"
command -v printing-press >/dev/null 2>&1 && echo "printing-press: present (go install skipped)"
[ -d ~/software-dev/cli-printing-press/.git ] && echo "cli-printing-press: cloned (clone skipped)"
[ -d ~/printing-press/library/.git ] && echo "printing-press library: cloned (clone skipped)"
[ -d ~/software-dev/lola-stories/.git ] && echo "lola-stories: cloned (clone skipped)"
( cd ~/printing-press/library/trello && go build -o trello-pp-cli ./cmd/trello-pp-cli && echo "trello-pp-cli: builds clean" )
```

Expected: every line prints its "skipped"/"clean" message. Any failure here means the corresponding section is wrong; fix the section and re-run.

- [ ] **Step 3: Confirm the build output runs**

Run: `~/printing-press/library/trello/trello-pp-cli --help | head -1`
Expected: the CLI help banner prints (proves the Task 5 build target path `./cmd/trello-pp-cli` and output name are correct).

- [ ] **Step 4: No commit**

This task only verifies; it produces no changes.

---

## Task 11: Open the pull request

**Files:** git/gh operations on `~/software-dev/bootstrap`.

- [ ] **Step 1: Push the branch**

Run:

```bash
cd ~/software-dev/bootstrap && git push -u origin feat/one-shot-cofounder-bootstrap
```

- [ ] **Step 2: Open the PR**

Run:

```bash
gh pr create --repo Lola-Stories/bootstrap --base main \
  --head feat/one-shot-cofounder-bootstrap \
  --title "feat: one-shot co-founder bootstrap (printing-press CLIs, Colima, lola-stories)" \
  --body "Upgrades the bootstrap so one curl-bash run leaves a Mac able to run \`trello doctor\` and (after \`infisical login\`) \`pnpm dev\`.

## Changes
- Brewfile: add \`go\`.
- install.sh: start Colima after Brewfile so the Docker daemon is up.
- install.sh: Printing-Press CLIs section (install the generator, clone \`mvanhorn/cli-printing-press\` and the private \`Lola-Stories/printing-press-library\`, build the CLIs we use).
- install.sh: clone \`lola-stories\`, then \`pnpm install --frozen-lockfile\` + \`prisma generate\` (no secrets needed; also defuses the stale-Prisma-client tsc papercut).
- zshrc: \`trello\` alias.
- install.sh: rewritten Next steps footer (verify trello, first dev run).

All new sections are idempotent (guarded by \`command -v\` / \`[[ -d ]]\` / \`colima status\`). Dry-run on an already-set-up machine is a full no-op.

Depends on the new private repo \`Lola-Stories/printing-press-library\` (created and seeded from the local library, 7 commits).

Spec: lola-stories \`docs/superpowers/specs/2026-05-20-bootstrap-one-shot-design.md\`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)"
```

Expected: prints the new PR URL.

- [ ] **Step 3: Report the PR URL** to the user for review.

---

## Self-review

**Spec coverage:** Brewfile `go` (Task 3), Colima section 2a (Task 4), Printing-Press CLIs section 2b (Task 5), clone lola-stories 2c (Task 6), pnpm install + prisma generate 2d (Task 7), zshrc alias section 3 (Task 8), footer rewrite section 4 (Task 9), migration / new private repo (Task 1), one PR (Task 11). Idempotency claims are exercised in Task 10. Every spec component maps to a task.

**Non-scope respected:** no `docker compose`, no upstream PRs, no `infisical login` automation, no CI on the new repo, no dotfiles changes, no other repos cloned. Matches the spec's "Deliberate non-scope".

**Type/name consistency:** `PP_LIB`, `CLI_PP_DIR`, `LOLA_DIR` are each defined once (Tasks 5, 5, 6) and reused only in later sections of the same script. `LOLA_DIR` is used in Task 7, defined in Task 6 which the plan requires to be inserted immediately before — consistent. Build target `./cmd/trello-pp-cli` and output `trello-pp-cli` match between Task 5, Task 10 Step 2, and Task 10 Step 3.

**No placeholders:** every step has exact commands, exact anchor text, and the full code block to insert.
