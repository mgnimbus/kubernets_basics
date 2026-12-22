#!/usr/bin/env bash
# usage: ./inject.sh --i-am-on-a-disposable-lab [--topics 01,02] [--random 3]
set -euo pipefail
# shellcheck source=/dev/null
source "$(dirname "${BASH_SOURCE[0]}")/faults.sh"

confirmed=0 topics="" count=1
while (( $# )); do
  case "$1" in
    --i-am-on-a-disposable-lab) confirmed=1; shift ;;
    --topics) topics="${2:?--topics needs a list, e.g. 01,02}"; shift 2 ;;
    --random) count="${2:?--random needs a number}"; shift 2 ;;
    *) die "unknown argument: $1" ;;
  esac
done
(( confirmed )) || die "add --i-am-on-a-disposable-lab"
[[ "$count" =~ ^[1-9][0-9]*$ ]] || die "--random needs a number above 0"
on_lab_host || die "this isn't the lab's control-plane node (cp)"
lab_cluster || die "kubectl doesn't reach the lab cluster (nodes cp, w1, w2)"
[[ ! -e "$KEY" ]] || die "faults are already active: run reset.sh first"

candidates=()
for entry in "${FAULTS[@]}"; do
  read -r id topic <<<"$entry"
  if [[ -z "$topics" || ",$topics," == *",$topic,"* ]]; then candidates+=("$id"); fi
done
(( ${#candidates[@]} )) || die "no faults for topics: $topics"
# control-plane faults go last, so the others can still take effect
mapfile -t selected < <(printf '%s\n' "${candidates[@]}" | shuf -n "$count" | awk '/^cp_/{late=late $0 "\n"; next} {print} END{printf "%s", late}')

mkdir -p "$STATE_DIR"
chmod 0700 "$STATE_DIR"
: > "$KEY"
chmod 0600 "$KEY"
echo "building the sandbox (up to a few minutes on a new cluster) ..."
setup_sandbox
for id in "${selected[@]}"; do
  printf '%s\n' "$id" >> "$KEY"      # before injecting, so reset covers a failed run
  "inject_$id"
done

cat <<MSG
${#selected[@]} fault(s) active. Give them a minute to show.

The healthy state:
  - every Deployment in namespaces drill and drill-b is fully rolled out, with the replicas it asks for
  - http://front in drill answers; pods can be created, scheduled and scaled
  - back has MODE=prod from its ConfigMap; worker can read /etc/cred/TOKEN; helper serves "ok"
Keep the probes, limits, quotas and init containers: repair them, don't remove them.

Grade: ./check.sh   Undo: ./reset.sh   Do not open $KEY
MSG
