#!/usr/bin/env bash
# ============================================================
#  Lola Stories Co-founder Bootstrap (wrapper)
#
#  This script delegates to marlinjai/bootstrap, the unified
#  profile-driven bootstrap repo. Behavior is unchanged: it runs
#  the lola-contributor profile, which is the same set of steps
#  this script used to do inline.
#
#  Plan: https://github.com/marlinjai/orchestrator/blob/master/docs/plans/2026-05-25-unified-marlinjai-bootstrap.md
#
#  Usage:
#    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Lola-Stories/bootstrap/main/install.sh)"
# ============================================================
set -euo pipefail
exec /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/marlinjai/bootstrap/main/bootstrap)" -- --profile lola-contributor "$@"
