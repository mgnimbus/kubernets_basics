#!/usr/bin/env bash
# usage: bash 01-reset.sh    (safe to run again)
set -uo pipefail
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/01-faults.sh"
on_lab_host || die "this isn't the lab's control-plane node (cp)"

if [[ -e "$KEY" ]]; then undo_cp; fi
until_ok() { local i; for i in {1..30}; do "$@" >/dev/null 2>&1 && return 0; sleep 4; done; return 1; }
until_ok kubectl get --raw=/readyz || die "the apiserver doesn't answer; the state is kept, run 01-reset.sh again"
kcm_ready() { [[ "$(kubectl get po -n kube-system -l component=kube-controller-manager -o jsonpath='{.items[0].status.containerStatuses[0].ready}')" == true ]]; }
until_ok kcm_ready || echo "warning: a control-plane pod isn't ready yet: k get po -n kube-system" >&2
kubectl delete ns -l cka-gate=01 --ignore-not-found --timeout=120s >/dev/null || die "the namespaces are still there; run 01-reset.sh again"
if [[ -e "$WORK/.gate-sandbox" ]]; then rm -rf -- "$WORK"; fi
sudo rm -rf -- "${STATE_DIR:?}"
echo "gate 01 reset"
