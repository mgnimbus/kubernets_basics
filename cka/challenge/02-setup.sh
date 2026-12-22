#!/usr/bin/env bash
# usage: bash 02-setup.sh --i-am-on-a-disposable-lab    (run it, don't read it)
set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/02-faults.sh"

[[ "${1:-}" == "--i-am-on-a-disposable-lab" ]] || die "add --i-am-on-a-disposable-lab"
on_lab_host || die "this isn't the lab's control-plane node (cp)"
lab_cluster || die "kubectl doesn't reach the lab cluster (nodes cp, w1, w2)"
[[ ! -e "$KEY" ]] || die "the gate is already set up: run 02-reset.sh first"

mkdir -p "$STATE_DIR"
chmod 0700 "$STATE_DIR"
touch "$KEY"                      # before anything changes, so reset covers a failed run
echo "building the sandbox (up to a few minutes on a new cluster) ..."
setup_sandbox
inject_all
echo "ready: open 02-challenge.md and start your timer"
