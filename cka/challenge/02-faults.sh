#!/usr/bin/env bash
# 02-faults.sh: sandbox and faults for gate 02, sourced by 02-setup.sh and 02-reset.sh. SEALED: learners don't read it.
# shellcheck disable=SC2034

STATE_DIR="$HOME/.local/state/cka-gate-02"
KEY="$STATE_DIR/active"
WORK="$HOME/gate2"

die() { printf '%s: ERROR: %s\n' "${0##*/}" "$*" >&2; exit 1; }
on_lab_host() { [[ "$(hostname)" == cp && -f /var/tmp/cka-prereqs-done ]]; }
lab_cluster() { [[ "$(kubectl get nodes -o name 2>/dev/null | sort | tr '\n' ' ')" == "node/cp node/w1 node/w2 " ]]; }

setup_sandbox() {
  mkdir -p "$WORK"
  touch "$WORK/.gate-sandbox"
  printf -- '-----BEGIN CERTIFICATE-----\ngate2-demo-not-a-real-certificate\n-----END CERTIFICATE-----\n' > "$WORK/ca.crt"
  kubectl apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Namespace
metadata:
  name: gate2
  labels:
    cka-gate: "02"
---
apiVersion: v1
kind: Namespace
metadata:
  name: gate2-q
  labels:
    cka-gate: "02"
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: api-cfg
  namespace: gate2
data:
  LOG_LEVEL: warn
  REGION: ap-south-2
---
apiVersion: v1
kind: Secret
metadata:
  name: api-cred
  namespace: gate2
stringData:
  token: 7c1f
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: banner
  namespace: gate2
data:
  index.html: v1
  footer.html: internal use only
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: site
  namespace: gate2
spec:
  replicas: 2
  selector:
    matchLabels:
      app: site
  template:
    metadata:
      labels:
        app: site
    spec:
      containers:
        - name: web
          image: nginx:1.27
          volumeMounts:
            - name: pages
              mountPath: /usr/share/nginx/html/index.html
              subPath: index.html
            - name: pages
              mountPath: /usr/share/nginx/html/footer.html
              subPath: footer.html
      volumes:
        - name: pages
          configMap:
            name: banner
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: calc
  namespace: gate2
spec:
  replicas: 1
  selector:
    matchLabels:
      app: calc
  template:
    metadata:
      labels:
        app: calc
    spec:
      containers:
        - name: calc
          image: nginx:1.27
          resources:
            requests:
              cpu: 50m
              memory: 64Mi
            limits:
              memory: 128Mi
        - name: metrics
          image: busybox:1.36
          command: ["sleep", "86400"]
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: old-web
  namespace: gate2
spec:
  replicas: 2
  selector:
    matchLabels:
      app: old-web
  template:
    metadata:
      labels:
        app: old-web
    spec:
      containers:
        - name: web
          image: nginx:1.27
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: team
  namespace: gate2-q
spec:
  hard:
    pods: "6"
    requests.memory: 512Mi
    limits.memory: 1Gi
YAML
  local d
  for d in site calc old-web; do
    kubectl rollout status "deploy/$d" -n gate2 --timeout=180s >/dev/null || die "the sandbox didn't become healthy; run 02-reset.sh"
  done
}

inject_all() {
  kubectl set image deploy/old-web web=nginx:1.29-rc -n gate2 >/dev/null
  kubectl create deploy batch --image=nginx:1.27 --replicas=4 -n gate2-q >/dev/null
  kubectl apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: gate2
spec:
  replicas: 2
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
        - name: api
          image: nginx:1.27
          env:
            - name: LOG_LEVEL
              valueFrom:
                configMapKeyRef:
                  name: api-cfg
                  key: log_level
          livenessProbe:
            tcpSocket:
              port: 8080
            initialDelaySeconds: 10
            periodSeconds: 5
          volumeMounts:
            - name: cred
              mountPath: /etc/cred
              readOnly: true
      volumes:
        - name: cred
          secret:
            secretName: api-creds
YAML
}
