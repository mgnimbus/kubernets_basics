#!/usr/bin/env bash
# Bootstrap kubeadm cluster on the lab nodes from your laptop.
# Usage: scripts/cluster-up.sh            # init CP + Calico + join workers
#        scripts/cluster-up.sh --prereqs  # only wait for node prerequisites (topic 10: do kubeadm by hand)
set -euo pipefail

cd "$(dirname "$0")/.."

AWS_PROFILE="${AWS_PROFILE:-obsrv}"
AWS_REGION="${AWS_REGION:-ap-south-2}"
KEY="${KEY:-$HOME/.ssh/linux101.pem}"
echo ">> AWS profile=$AWS_PROFILE region=$AWS_REGION"

CALICO_VERSION="${CALICO_VERSION:-v3.33.1}" # latest as of 2026-12-14; check https://github.com/projectcalico/calico/releases for latest
POD_CIDR="192.168.0.0/16"
SSH_OPTS=(-i "$KEY" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10)

# Find nodes by tag (state lives in S3 and is managed by the GH workflow).
lookup() {
  aws ec2 describe-instances --profile "$AWS_PROFILE" --region "$AWS_REGION" \
    --filters "Name=tag:Project,Values=cka-lab" "Name=tag:Role,Values=$1" "Name=instance-state-name,Values=running" \
    --query 'Reservations[].Instances[].PublicIpAddress' --output text | tr '\t' '\n'
}
cp_ip="$(lookup cp)"
mapfile -t worker_ips < <(lookup worker)
[[ -n "$cp_ip" ]] || { echo "no running cka-lab control plane found" >&2; exit 1; }
echo ">> cp=$cp_ip workers=${worker_ips[*]}"

wait_ready() {
  local ip="$1"
  echo ">> waiting for prerequisites on $ip"
  until ssh "${SSH_OPTS[@]}" "ubuntu@$ip" 'test -f /var/tmp/cka-prereqs-done' 2>/dev/null; do sleep 10; done
}

for ip in "$cp_ip" "${worker_ips[@]}"; do wait_ready "$ip"; done

if [[ "${1:-}" == "--prereqs" ]]; then
  echo ">> prerequisites done. ssh -i $KEY ubuntu@$cp_ip"
  exit 0
fi

echo ">> kubeadm init on cp ($cp_ip)"
ssh "${SSH_OPTS[@]}" "ubuntu@$cp_ip" bash -s <<REMOTE
set -euo pipefail
if [[ ! -f /etc/kubernetes/admin.conf ]]; then
  sudo kubeadm init --pod-network-cidr=$POD_CIDR
fi
mkdir -p \$HOME/.kube
sudo cp /etc/kubernetes/admin.conf \$HOME/.kube/config
sudo chown \$(id -u):\$(id -g) \$HOME/.kube/config
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/$CALICO_VERSION/manifests/calico.yaml
REMOTE

join_cmd="$(ssh "${SSH_OPTS[@]}" "ubuntu@$cp_ip" 'sudo kubeadm token create --print-join-command')"

for ip in "${worker_ips[@]}"; do
  echo ">> joining worker $ip"
  ssh "${SSH_OPTS[@]}" "ubuntu@$ip" "test -f /etc/kubernetes/kubelet.conf || sudo $join_cmd"
done

echo ">> waiting for nodes"
ssh "${SSH_OPTS[@]}" "ubuntu@$cp_ip" 'kubectl wait --for=condition=Ready node --all --timeout=300s && kubectl get nodes -o wide'
echo ">> done. ssh -i $KEY ubuntu@$cp_ip"
