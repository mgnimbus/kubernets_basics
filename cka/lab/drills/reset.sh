#!/usr/bin/env bash
# usage: ./reset.sh    (safe to run again)
set -uo pipefail
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/faults.sh"
on_lab_host || die "this isn't the lab's control-plane node (cp)"

if [[ -e "$KEY" ]]; then
  while read -r id; do "undo_$id" </dev/null || echo "warning: one undo step failed" >&2; done < "$KEY"
fi
until_ok() { local i; for i in {1..30}; do "$@" >/dev/null 2>&1 && return 0; sleep 4; done; return 1; }
until_ok kubectl get --raw=/readyz || die "the apiserver doesn't answer; the state is kept, run reset.sh again"
for c in kube-scheduler kube-controller-manager; do
  until_ok cp_pod_ready "$c" || echo "warning: $c isn't ready yet: k get po -n kube-system" >&2
done
# only namespaces that inject.sh created (deleting them needs a working controller-manager)
kubectl delete ns -l cka-drill=true --ignore-not-found --timeout=120s >/dev/null || die "the namespaces are still there; run reset.sh again"
sudo rm -rf -- "${STATE_DIR:?}"
echo "drill lab reset"
