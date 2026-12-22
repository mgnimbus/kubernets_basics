#!/usr/bin/env bash
# usage: ./check.sh    (read-only; run it as often as you like)
set -uo pipefail
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/faults.sh"
on_lab_host || die "this isn't the lab's control-plane node (cp)"
[[ -s "$KEY" ]] || die "no active faults: run inject.sh first"
mapfile -t ids < "$KEY"      # not a read loop: kubectl exec would eat its stdin

n=0 fail=0
for id in "${ids[@]}"; do
  n=$((n + 1))
  if "check_$id" </dev/null; then
    printf '  PASS  fault %d\n' "$n"
  else
    printf '  FAIL  fault %d\n' "$n"
    fail=$((fail + 1))
  fi
done
printf 'Result: %d of %d fixed\n' "$((n - fail))" "$n"
(( fail == 0 ))
