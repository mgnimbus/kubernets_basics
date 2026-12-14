#!/usr/bin/env bash
# 00-setup.sh: set up the sealed 00 challenge on the lab control-plane node.
# Run it, don't read it: it injects the faults you are graded on.
# usage (on cp, as ubuntu):  bash 00-setup.sh && bash --rcfile ~/.c00rc -i
# Undo with 00-reset.sh. UNTESTED on the lab: report anything that fails.
set -euo pipefail

[[ -d /etc/kubernetes/manifests ]] || { echo "run this on the control-plane node (cp)" >&2; exit 1; }
kubectl get no >/dev/null || { echo "kubectl can't reach the cluster from this shell" >&2; exit 1; }

kubectl create ns c00
kubectl run imm --image=nginx:1.27 -l app=imm -n c00
kubectl create deploy web --image=nginx:1.27 --replicas=4 -n c00
kubectl apply -n c00 -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata: {name: duo}
spec:
  containers:
  - {name: main, image: nginx:1.27}
  - name: tail-q7
    image: busybox:1.36
    command: ["sh", "-c", "echo hello-from-the-second-container; sleep 1d"]
EOF
mkdir -p /tmp/c00

cat > ~/.c00rc <<'RC'
[ -f ~/.bashrc ] && . ~/.bashrc
alias k='kubectl --request-timeout=1ms'
complete -F _c00_nothing k
export do='--dry-run=client -o json' now='--force --grace-period 0'
RC

kubectl wait --for=condition=Ready pod/imm pod/duo -n c00 --timeout=120s >/dev/null
echo "ready. start the challenge shell:  bash --rcfile ~/.c00rc -i   (then start your 20-min timer)"
