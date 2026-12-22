#!/usr/bin/env bash
# usage: bash 02-reset.sh    (safe to run again)
set -uo pipefail
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/02-faults.sh"
on_lab_host || die "this isn't the lab's control-plane node (cp)"

kubectl delete ns -l cka-gate=02 --ignore-not-found --timeout=120s >/dev/null || die "the namespaces are still there; run 02-reset.sh again"
if [[ -e "$WORK/.gate-sandbox" ]]; then rm -rf -- "$WORK"; fi
rm -rf -- "${STATE_DIR:?}"
echo "gate 02 reset"
