#!/usr/bin/env bash
# 00-reset.sh: remove everything 00-setup.sh created. Exit the challenge shell first.
# usage (on cp, as ubuntu):  bash 00-reset.sh
set -euo pipefail
kubectl delete ns c00 --ignore-not-found --wait=false
rm -rf -- /tmp/c00 "$HOME/.c00rc"
echo "reset done"
