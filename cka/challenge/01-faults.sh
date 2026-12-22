#!/usr/bin/env bash
# 01-faults.sh: sandbox and faults for gate 01, sourced by 01-setup.sh and 01-reset.sh. SEALED: learners don't read it.
# shellcheck disable=SC2034

STATE_DIR="$HOME/.local/state/cka-gate-01"
KEY="$STATE_DIR/active"
WORK="$HOME/gate1"
MANIFESTS=/etc/kubernetes/manifests

die() { printf '%s: ERROR: %s\n' "${0##*/}" "$*" >&2; exit 1; }
on_lab_host() { [[ "$(hostname)" == cp && -f /var/tmp/cka-prereqs-done ]]; }
lab_cluster() { [[ "$(kubectl get nodes -o name 2>/dev/null | sort | tr '\n' ' ')" == "node/cp node/w1 node/w2 " ]]; }

setup_sandbox() {
  mkdir -p "$WORK"
  touch "$WORK/.gate-sandbox"
  kubectl apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Namespace
metadata:
  name: gate1
  labels:
    cka-gate: "01"
---
apiVersion: v1
kind: Namespace
metadata:
  name: gate1-b
  labels:
    cka-gate: "01"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: pay
  namespace: gate1
spec:
  replicas: 3
  selector:
    matchLabels:
      app: pay
  template:
    metadata:
      labels:
        app: pay
        tier: api
    spec:
      containers:
        - name: pay
          image: nginx:1.27
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cart
  namespace: gate1-b
  labels:
    team: core
spec:
  replicas: 1
  selector:
    matchLabels:
      app: cart
  template:
    metadata:
      labels:
        app: cart
    spec:
      containers:
        - name: cart
          image: httpd:2.4
          env:
            - name: CURRENCY
              value: INR
---
apiVersion: v1
kind: Service
metadata:
  name: shop
  namespace: gate1
spec:
  selector:
    app: shop-web
  ports:
    - port: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop
  namespace: gate1
spec:
  replicas: 3
  selector:
    matchLabels:
      app: shop
  template:
    metadata:
      labels:
        app: shop
    spec:
      containers:
        - name: web
          image: nginx:1.27.x
          command: ["nginxd", "-g", "daemon off;"]
YAML
  kubectl rollout status deploy/pay -n gate1 --timeout=180s >/dev/null || die "the sandbox didn't become healthy; run 01-reset.sh"
  kubectl rollout status deploy/cart -n gate1-b --timeout=180s >/dev/null || die "the sandbox didn't become healthy; run 01-reset.sh"
  cat > "$WORK/report.yaml" <<'YAML'
apiVersion: apps/v1beta1
kind: Deployment
metadata:
  name: report
  namespace: gate1
spec:
  replicas: 2
  selector:
    matchLabels:
      app: report
      track: stable
  template:
    metadata:
      labels:
        app: report
    spec:
      restartPolicy: OnFailure
      containers:
        - name: report
          image: nginx:1.27
YAML
}

inject_cp() {
  local old
  sudo cp "$MANIFESTS/kube-controller-manager.yaml" "$STATE_DIR/kube-controller-manager.yaml"
  old="$(sudo crictl ps -q --name kube-controller-manager | head -1)"
  sudo sed -i 's#- --kubeconfig=/etc/kubernetes/controller-manager.conf#- --kubeconfig=/etc/kubernetes/controller-manger.conf#' "$MANIFESTS/kube-controller-manager.yaml"
  for _ in {1..45}; do                      # wait until the old container is gone
    sudo crictl ps -q --name kube-controller-manager | grep -qx "$old" || break
    sleep 2
  done
  kubectl create deploy idle --image=nginx:1.27 --replicas=2 -n gate1 >/dev/null
}
undo_cp() {
  if [[ -f "$STATE_DIR/kube-controller-manager.yaml" ]]; then
    sudo cp "$STATE_DIR/kube-controller-manager.yaml" "$MANIFESTS/kube-controller-manager.yaml"
  fi
}
