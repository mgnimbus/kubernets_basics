#!/usr/bin/env bash
# faults.sh: fault library for the CKA drills, sourced by inject/check/reset. SEALED: learners don't read it.
# shellcheck disable=SC2034

STATE_DIR="${DRILL_STATE:-$HOME/.local/state/cka-drill}"
KEY="$STATE_DIR/answer-key"
NS=drill
NSB=drill-b
MANIFESTS=/etc/kubernetes/manifests

die() { printf '%s: ERROR: %s\n' "${0##*/}" "$*" >&2; exit 1; }

# Guard: only the kubeadm lab built by cka/lab (host cp, prereqs marker, nodes cp/w1/w2).
on_lab_host() { [[ "$(hostname)" == cp && -f /var/tmp/cka-prereqs-done ]]; }
lab_cluster() { [[ "$(kubectl get nodes -o name 2>/dev/null | sort | tr '\n' ' ')" == "node/cp node/w1 node/w2 " ]]; }

FAULTS=(            # "<id> <topic>"; ids starting with cp_ break the control plane and are injected last
  "front_image 01"
  "front_selector 01"
  "worker_command 01"
  "cp_scheduler 01"
  "cp_kcm 01"
  "back_key 02"
  "worker_secret 02"
  "back_liveness 02"
  "front_readiness 02"
  "worker_memory 02"
  "jobs_quota 02"
  "helper_init 02"
)

setup_sandbox() {
  kubectl apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Namespace
metadata:
  name: drill
  labels:
    cka-drill: "true"
---
apiVersion: v1
kind: Namespace
metadata:
  name: drill-b
  labels:
    cka-drill: "true"
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: settings
  namespace: drill
data:
  MODE: prod
---
apiVersion: v1
kind: Secret
metadata:
  name: cred
  namespace: drill
stringData:
  TOKEN: t0k3n
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: front
  namespace: drill
spec:
  replicas: 2
  selector:
    matchLabels:
      app: front
  template:
    metadata:
      labels:
        app: front
    spec:
      containers:
        - name: web
          image: nginx:1.27
          readinessProbe:
            httpGet:
              path: /
              port: 80
            periodSeconds: 5
---
apiVersion: v1
kind: Service
metadata:
  name: front
  namespace: drill
spec:
  selector:
    app: front
  ports:
    - port: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: back
  namespace: drill
spec:
  replicas: 2
  selector:
    matchLabels:
      app: back
  template:
    metadata:
      labels:
        app: back
    spec:
      containers:
        - name: api
          image: nginx:1.27
          env:
            - name: MODE
              valueFrom:
                configMapKeyRef:
                  name: settings
                  key: MODE
          livenessProbe:
            httpGet:
              path: /
              port: 80
            periodSeconds: 5
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: worker
  namespace: drill
spec:
  replicas: 1
  selector:
    matchLabels:
      app: worker
  template:
    metadata:
      labels:
        app: worker
    spec:
      containers:
        - name: worker
          image: busybox:1.36
          command: ["sleep", "86400"]
          resources:
            requests:
              cpu: 50m
              memory: 32Mi
            limits:
              cpu: 100m
              memory: 64Mi
          volumeMounts:
            - name: cred
              mountPath: /etc/cred
              readOnly: true
      volumes:
        - name: cred
          secret:
            secretName: cred
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: helper
  namespace: drill
spec:
  replicas: 1
  selector:
    matchLabels:
      app: helper
  template:
    metadata:
      labels:
        app: helper
    spec:
      initContainers:
        - name: prep
          image: busybox:1.36
          command: ["sh", "-c", "echo ok > /work/index.html"]
          volumeMounts:
            - name: html
              mountPath: /work
      containers:
        - name: web
          image: nginx:1.27
          volumeMounts:
            - name: html
              mountPath: /usr/share/nginx/html
      volumes:
        - name: html
          emptyDir: {}
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: cap
  namespace: drill-b
spec:
  hard:
    pods: "5"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: jobs
  namespace: drill-b
spec:
  replicas: 3
  selector:
    matchLabels:
      app: jobs
  template:
    metadata:
      labels:
        app: jobs
    spec:
      containers:
        - name: jobs
          image: nginx:1.27
YAML
  local d
  for d in front back worker helper; do
    kubectl rollout status "deploy/$d" -n "$NS" --timeout=180s >/dev/null || die "the sandbox didn't become healthy; run reset.sh"
  done
  kubectl rollout status deploy/jobs -n "$NSB" --timeout=180s >/dev/null || die "the sandbox didn't become healthy; run reset.sh"
}

# ---- helpers ----
jp() { kubectl get "$1" "$2" -n "$3" -o jsonpath="$4" 2>/dev/null; }
patch_deploy() { kubectl patch deploy "$1" -n "$NS" --type=json -p "$2" >/dev/null; }
C0=/spec/template/spec/containers/0

deploy_ready() {    # name namespace: rolled out completely, current template, all ready
  local want have upd rdy gen obs
  IFS='|' read -r want have upd rdy gen obs < <(jp deploy "$1" "$2" \
    '{.spec.replicas}|{.status.replicas}|{.status.updatedReplicas}|{.status.readyReplicas}|{.metadata.generation}|{.status.observedGeneration}{"\n"}') || return 1
  [[ -n "$want" && "$want" -gt 0 && "$have" == "$want" && "$upd" == "$want" && "$rdy" == "$want" && "$gen" == "$obs" ]]
}
replicas_kept() { [[ "$(jp deploy "$1" "$2" '{.spec.replicas}')" == "$3" ]]; }

backup_manifest() { sudo cp "$MANIFESTS/$1" "$STATE_DIR/$1"; }
restore_manifest() { if [[ -f "$STATE_DIR/$1" ]]; then sudo cp "$STATE_DIR/$1" "$MANIFESTS/$1"; fi; }
cp_pod_ready() {    # component label
  [[ "$(kubectl get po -n kube-system -l "component=$1" -o jsonpath='{.items[0].status.containerStatuses[0].ready}' 2>/dev/null)" == true ]]
}

# ---- topic 01 ----
inject_front_image() { kubectl set image deploy/front web=nginx:1.27-alpne -n "$NS" >/dev/null; }
check_front_image() { deploy_ready front "$NS" && replicas_kept front "$NS" 2 && [[ "$(jp deploy front "$NS" '{.spec.template.spec.containers[0].image}')" == nginx:* ]]; }
undo_front_image() { :; }        # reset.sh deletes the namespaces

inject_front_selector() { kubectl patch svc front -n "$NS" --type=merge -p '{"spec":{"selector":{"app":"frontend"}}}' >/dev/null; }
check_front_selector() {
  local ips
  ips="$(kubectl get endpointslices -n "$NS" -l kubernetes.io/service-name=front -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' 2>/dev/null | grep -c .)" || return 1
  [[ "$ips" -eq 2 && -n "$(jp svc front "$NS" '{.spec.selector}')" ]]
}
undo_front_selector() { :; }

inject_worker_command() { patch_deploy worker "[{\"op\":\"replace\",\"path\":\"$C0/command\",\"value\":[\"sleep 86400\"]}]"; }
check_worker_command() { deploy_ready worker "$NS" && [[ "$(jp deploy worker "$NS" '{.spec.template.spec.containers[0].image}')" == busybox:* ]]; }
undo_worker_command() { :; }

inject_cp_scheduler() {
  backup_manifest kube-scheduler.yaml
  sudo sed -i 's#--kubeconfig=/etc/kubernetes/scheduler.conf#--kubeconfig=/etc/kubernetes/schedular.conf#' "$MANIFESTS/kube-scheduler.yaml"
  kubectl rollout restart deploy/helper -n "$NS" >/dev/null
}
check_cp_scheduler() { cp_pod_ready kube-scheduler && [[ "$(kubectl get po -n "$NS" --field-selector=status.phase=Pending -o jsonpath='{.items[?(@.spec.nodeName=="")].metadata.name}' 2>/dev/null)" == "" ]]; }
undo_cp_scheduler() { restore_manifest kube-scheduler.yaml; }

inject_cp_kcm() {
  backup_manifest kube-controller-manager.yaml
  sudo sed -i 's#--root-ca-file=/etc/kubernetes/pki/ca.crt#--root-ca-file=/etc/kubernetes/pki/ca.cert#' "$MANIFESTS/kube-controller-manager.yaml"
}
check_cp_kcm() { cp_pod_ready kube-controller-manager; }
undo_cp_kcm() { restore_manifest kube-controller-manager.yaml; }

# ---- topic 02 ----
inject_back_key() { patch_deploy back "[{\"op\":\"replace\",\"path\":\"$C0/env/0/valueFrom/configMapKeyRef/key\",\"value\":\"mode\"}]"; }
check_back_key() {
  deploy_ready back "$NS" && [[ "$(jp deploy back "$NS" '{.spec.template.spec.containers[0].env[?(@.name=="MODE")].valueFrom.configMapKeyRef.name}')" == settings ]] \
    && [[ "$(kubectl exec -n "$NS" deploy/back -- printenv MODE 2>/dev/null)" == prod ]]
}
undo_back_key() { :; }

inject_worker_secret() { patch_deploy worker '[{"op":"replace","path":"/spec/template/spec/volumes/0/secret/secretName","value":"creds"}]'; }
check_worker_secret() { deploy_ready worker "$NS" && [[ "$(kubectl exec -n "$NS" deploy/worker -- cat /etc/cred/TOKEN 2>/dev/null)" == t0k3n ]]; }
undo_worker_secret() { :; }

inject_back_liveness() { patch_deploy back "[{\"op\":\"replace\",\"path\":\"$C0/livenessProbe/httpGet/port\",\"value\":8080}]"; }
check_back_liveness() { deploy_ready back "$NS" && [[ "$(jp deploy back "$NS" '{.spec.template.spec.containers[0].livenessProbe.httpGet.port}')" == 80 ]]; }
undo_back_liveness() { :; }

inject_front_readiness() { patch_deploy front "[{\"op\":\"replace\",\"path\":\"$C0/readinessProbe/httpGet/path\",\"value\":\"/healthy\"}]"; }
check_front_readiness() { deploy_ready front "$NS" && [[ -n "$(jp deploy front "$NS" '{.spec.template.spec.containers[0].readinessProbe}')" ]]; }
undo_front_readiness() { :; }

inject_worker_memory() { patch_deploy worker "[{\"op\":\"replace\",\"path\":\"$C0/resources/requests/memory\",\"value\":\"1Mi\"},{\"op\":\"replace\",\"path\":\"$C0/resources/limits/memory\",\"value\":\"1Mi\"}]"; }
check_worker_memory() { deploy_ready worker "$NS" && [[ "$(jp deploy worker "$NS" '{.spec.template.spec.containers[0].resources.limits.memory}')" =~ ^([0-9]+Mi|[0-9]+Gi)$ ]]; }
undo_worker_memory() { :; }

inject_jobs_quota() {
  kubectl patch quota cap -n "$NSB" --type=merge -p '{"spec":{"hard":{"pods":"1"}}}' >/dev/null
  kubectl delete po -n "$NSB" -l app=jobs --wait=false >/dev/null
}
check_jobs_quota() { deploy_ready jobs "$NSB" && replicas_kept jobs "$NSB" 3 && [[ -n "$(jp quota cap "$NSB" '{.spec.hard.pods}')" ]]; }
undo_jobs_quota() { :; }

inject_helper_init() { patch_deploy helper '[{"op":"replace","path":"/spec/template/spec/initContainers/0/command","value":["sh","-c","echo ok > /wrok/index.html"]}]'; }
check_helper_init() { deploy_ready helper "$NS" && [[ "$(kubectl exec -n "$NS" deploy/helper -c web -- cat /usr/share/nginx/html/index.html 2>/dev/null)" == ok ]]; }
undo_helper_init() { :; }
