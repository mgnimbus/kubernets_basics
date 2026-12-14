# CKA Lab: kubeadm on EC2

1 control plane (`cp`) + 2 workers (`w1`, `w2`), all Ubuntu 24.04 on t3.medium. Containerd and Calico CNI (Calico supports NetworkPolicy). kubeadm, kubelet and kubectl are pinned to `k8s_minor` (default **1.37**, which matches the exam).

Rough cost: about **$0.13/h** for 3 × t3.medium plus about 60 GB of gp3, around $5/month while it exists. Check current pricing for your region. **Tear it down after every session.**

## One-time setup

1. Add the AWS keys to this repo. They're the same IAM user as linux101, and it needs EC2/VPC create/delete plus S3 access to the state bucket:
   ```bash
   gh secret set AWS_ACCESS_KEY_ID     -R mgnimbus/kubernets_basics
   gh secret set AWS_SECRET_ACCESS_KEY -R mgnimbus/kubernets_basics
   ```
2. The workflow has to be on `main` on GitHub before `gh workflow run` can find it.

## Each session

In Claude Code, just say **"let's start"** or **"let's end"** (see the repo `CLAUDE.md`). The manual equivalent is below; profile `obsrv`, region `ap-south-2`:

```bash
# start
gh secret set ALLOWED_SSH_CIDR --body "$(curl -s https://checkip.amazonaws.com)/32"
gh workflow run cka-lab.yaml -f action=apply            # -f k8s_minor=1.36 for upgrade drills
gh run watch "$(gh run list --workflow=cka-lab.yaml -L1 --json databaseId -q '.[0].databaseId')" --exit-status
cka/lab/scripts/cluster-up.sh                           # ~5 min: kubeadm init + Calico + join
ssh -i ~/.ssh/linux101.pem ubuntu@<cp-ip>

# end
gh workflow run cka-lab.yaml -f action=destroy -f confirm=DESTROY
```

EBS root volumes are deleted when the instances are destroyed (`delete_on_termination = true`). The destroy run fails if any instance or volume tagged `Project=cka-lab` is left over.

## Variants

| Need | How |
|---|---|
| Topic 10: run kubeadm init/join by hand | `scripts/cluster-up.sh --prereqs`, then follow the topic |
| Local terraform (debugging only) | `cp terraform.tfvars.example terraform.tfvars`, then `AWS_PROFILE=obsrv terraform init` (same S3 state as CI) |
| Topic 10: upgrade drill | set `k8s_minor = "1.36"` before apply and build the cluster. Before upgrading to 1.37, switch `/etc/apt/sources.list.d/kubernetes.list` to `v1.37` on **every** node; the repo is pinned per minor, and forgetting this is a real exam gotcha |
| Different Calico version | `CALICO_VERSION=v3.x.y scripts/cluster-up.sh` |
| Reset a broken cluster fast | say "let's end" then "let's start" (~10 min) |

## Sanity checks after `cluster-up.sh`

```bash
k get no -o wide                       # 3 nodes Ready, same v1.37.x
k get po -n kube-system                # calico-*, coredns, etcd-cp, kube-* all Running
sudo crictl ps                         # on any node
grep SystemdCgroup /etc/containerd/config.toml   # true
etcdctl version                        # client present for topic 11
```

## Notes
- The security group allows SSH and NodePorts (30000–32767) from your IP only, plus all traffic between nodes.
- `source_dest_check = false` lets pod traffic route cleanly between nodes.
- Nodes match the exam task hosts: `k` and bash completion are preconfigured in `/etc/bash.bashrc` (root included), and `yq`, `curl`, `wget` and `man` are installed. `$do`/`$now` and `~/.vimrc` aren't preloaded. Set them up each session with the per-host routine in topic 00.
- No LoadBalancer controller is installed, so `type: LoadBalancer` services stay `<pending>`. That's expected on kubeadm and worth knowing.
