# 02 · App Config: ConfigMaps, Secrets, Probes, Resources, Multi-container

Back to: [Progress](progress.md) · [Flashcards](FLASHCARDS.md#02-app-config) · [01 Architecture](01-architecture-core-objects.md)

**Domain:** Workloads & Scheduling (15%). Resource and QoS issues also come up a lot in Troubleshooting. · **Est.:** 4h · **Prereqs:** [01](01-architecture-core-objects.md)

**Docs to know:** Tasks → Configure Pods and Containers → *Configure a Pod to Use a ConfigMap*, *Configure Liveness, Readiness and Startup Probes*, *Assign Memory/CPU Resources* · Concepts → Workloads → Pods → *Sidecar Containers* / *Init Containers* · Policy → *Limit Ranges* / *Resource Quotas*

**Lab-verified:** not yet (offline checks: yq parse, `bash -n`, 2026-12-14). Run every block on the lab and note anything that differs.

**Setup:** the examples use namespace `app`: run `k create ns app` once per lab.

## Objectives
- Inject config as env vars, `envFrom` and volumes, and know which forms pick up updates.
- Create every common Secret type imperatively, and know what "base64" actually protects (nothing).
- Write liveness, readiness and startup probes and predict what each failure does.
- Set requests and limits, predict QoS class and OOM/throttle behaviour, and use LimitRange and ResourceQuota.
- Build init containers and native sidecars.

## Flashcards

In [FLASHCARDS.md → 02 App Config](FLASHCARDS.md#02-app-config) (11 cards): the mental model, then one per section below, in this order. Skim them daily while you're on 02 and 03.

## Mental model: what each field does to a running pod

| Pod spec field | Takes effect | A change needs |
|---|---|---|
| `env` / `envFrom` (cm, secret) | at container start | a pod restart (`k rollout restart`) |
| cm/secret **volume** | at start, then synced by the kubelet | nothing (≈1 min delay); `subPath` mounts never update |
| `livenessProbe` failure | restarts the container | — |
| `readinessProbe` failure | removes the pod from Service endpoints | — |
| `resources.requests` | scheduling | bare pod: in place via the `resize` subresource (stable since v1.35); Deployment: a template change rolls new pods |
| `resources.limits` | runtime: CPU throttled, memory over limit → OOMKilled | same as requests |

## Command and args

- `command` replaces the image ENTRYPOINT; `args` replaces CMD. Setting `command` ignores both ENTRYPOINT and CMD.
- With `k run`, everything after `--` is **args**; `--command --` makes it the **command**.
- Kubernetes expands `$(VAR)` in `command`/`args`; `$VAR` is left to the shell.

| Dockerfile | Pod spec | Meaning |
|---|---|---|
| `ENTRYPOINT` | `command` | the executable |
| `CMD` | `args` | default arguments |

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: sleeper
  namespace: app
spec:
  containers:
    - name: sleeper
      image: busybox:1.36
      command: ["sleep"]
      args: ["3600"]
```

```bash
k run sleeper --image=busybox:1.36 -n app -- sleep 3600                    # args only
k run sleeper-cmd --image=busybox:1.36 -n app $do --command -- sleep 3600 > sleeper.yaml   # command
k apply -f sleeper.yaml
k get po sleeper-cmd -n app -o jsonpath='{.spec.containers[0].command} {.spec.containers[0].args}'
k explain pod.spec.containers.command
```

## Environment variables and the downward API

- `env[]` sets single values; `envFrom[]` imports every key of a ConfigMap or Secret.
- The downward API exposes pod facts: `fieldRef` (`metadata.name`, `spec.nodeName`, `status.podIP`) and `resourceFieldRef` (`limits.memory`).
- `envFrom` imports every key, including file keys such as `app.conf`: variable names may use any printable ASCII character except `=` (stable since v1.34; kubernetes.io for v1.37, checked 2026-12-22; not tested on the lab). ⚠️ A shell can't read `$app.conf`, so mount file keys as a volume.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: env-demo
  namespace: app
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "echo $(GREETING) from $MY_POD; sleep 3600"]
      env:
        - name: GREETING
          value: "hello"
        - name: MY_POD
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        - name: MEM_LIMIT
          valueFrom:
            resourceFieldRef:
              resource: limits.memory
```

```bash
k run env-run --image=nginx --env="APP_COLOR=blue" -n app
k set env deploy/web LOG=debug -n app                         # triggers a rollout
k set env deploy/web --from=configmap/app -n app              # every key of a cm
k set env deploy/web --list -n app
k exec env-demo -n app -- printenv GREETING MY_POD
```

## ConfigMap

A ConfigMap holds non-secret configuration as key/value pairs, outside the container image. The same image can then run in dev and prod with different settings.

- A key holds either one value (`MODE: prod`) or a whole file (`app.conf: |`). Key names may use letters, digits, `-`, `_` and `.`.
- All values are strings, so quote numbers and booleans in YAML (`"3"`, `"true"`). Unquoted, the apiserver rejects them. The total size limit is 1 MiB.
- The pod and the ConfigMap must be in the same namespace.
- ⚠️ Environment variables are fixed when the container starts. Only volume mounts pick up edits, within about a minute, and `subPath` mounts never do.
- The examples are bare pods. In a Deployment the same fields go under `spec.template.spec`.

The subsections below all use this one:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app
  namespace: app
data:
  MODE: prod
  RETRIES: "3"             # quoted: values must be strings
  app.conf: |              # a whole file under one key
    log_level=info
    port=8080
```

### Create it from values, files or an env file

The flag decides which keys you get, and the pod refers to those keys, so check them before you write the pod.

```bash
printf 'log_level=info\nport=8080\n' > app.conf
printf 'MODE=prod\nRETRIES=3\n' > app.env
k create cm app --from-literal=MODE=prod --from-literal=RETRIES=3 --from-file=app.conf -n app $do   # the manifest above
k create cm app --from-file=cfg=app.conf -n app $do        # same file, but the key is "cfg"
k create cm app-env --from-env-file=app.env -n app $do     # one key per line of the file
```

| Flag | Keys you get |
|---|---|
| `--from-literal=MODE=prod` | `MODE` |
| `--from-file=app.conf` | `app.conf` (the file name), holding the whole file |
| `--from-file=cfg=app.conf` | `cfg`, holding the whole file |
| `--from-file=conf.d/` | one key per file in the directory; subdirectories are ignored |
| `--from-env-file=app.env` | `MODE` and `RETRIES`, one per line |

**Fails when:** you mix `--from-env-file` with the other two (`from-env-file cannot be combined with from-file or from-literal`). ⚠️ `--from-file=app.env` gives no error, but you get one key called `app.env` instead of `MODE` and `RETRIES`.

### One key as an environment variable

Use it when the app needs a few values, or expects a different variable name from the key.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: cm-one-key
  namespace: app
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sleep", "3600"]
      env:
        - name: APP_MODE           # the name the app sees
          valueFrom:
            configMapKeyRef:
              name: app            # the ConfigMap
              key: MODE            # the key inside it
```

**Result:** `k exec cm-one-key -n app -- printenv APP_MODE` prints `prod`. No other key reaches the container. To pass the value as a flag, use `$(APP_MODE)` in `command` or `args`, e.g. `args: ["--mode=$(APP_MODE)"]`.

**Fails when:** the ConfigMap or the key is missing. The pod shows `CreateContainerConfigError`, and its events say `configmap "app" not found` or `couldn't find key MODE in ConfigMap app/app`. The kubelet keeps retrying, so the pod starts by itself once you create what's missing. With `optional: true` next to `key`, it starts without the variable instead.

### Every key as environment variables

Use it when the keys are already named the way the app expects.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: cm-all-keys
  namespace: app
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sleep", "3600"]
      envFrom:
        - configMapRef:
            name: app
          # prefix: APP_           # optional: gives APP_MODE, APP_RETRIES, …
```

**Result:** `k exec cm-all-keys -n app -- printenv MODE RETRIES` prints `prod` and `3`. The file key arrives too, as a variable named `app.conf`: names may use any printable ASCII character except `=` (stable since v1.34; kubernetes.io, checked 2026-12-22; not tested on the lab). A shell can't read it as `$app.conf`, so mount file keys as a volume.

**Fails when:** the ConfigMap is missing: `CreateContainerConfigError`, as above. A key you expected but that isn't in the ConfigMap gives no error; the variable just isn't there.

**Doesn't do:** follow edits. After changing the ConfigMap, run `k rollout restart` on a Deployment, or recreate a bare pod.

### Keys as files in a volume

Use it for config files, or when the app can reload changes without a restart. It takes two parts: `volumes` names the ConfigMap, and `volumeMounts` places it in a container.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: cm-files
  namespace: app
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sleep", "3600"]
      volumeMounts:
        - name: config             # must match a name under volumes
          mountPath: /etc/app      # a directory; hides anything the image has in it
          readOnly: true
  volumes:
    - name: config
      configMap:
        name: app
        items:                     # leave out to get one file per key
          - key: app.conf
            path: app.conf         # file name under mountPath
```

**Result:** `k exec cm-files -n app -- ls /etc/app` shows only `app.conf`. Without `items` it shows `MODE`, `RETRIES` and `app.conf`, each file holding that key's value. Edits to the ConfigMap reach the files within about a minute, but the app still has to reread them.

**Fails when:** the ConfigMap, or a key listed in `items`, is missing. The pod stays in `ContainerCreating` with a `FailedMount` event. That is a different status from the env forms, which show `CreateContainerConfigError`. With `optional: true` under `configMap`, a missing ConfigMap gives an empty directory.

### One file in a directory that already has files

Use `subPath` when the target directory holds files you must keep. Mounting the volume at `/etc` would hide everything in it; this adds one file.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: cm-subpath
  namespace: app
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sleep", "3600"]
      volumeMounts:
        - name: config
          mountPath: /etc/app.conf   # the full file path, not a directory
          subPath: app.conf          # the key (or the path set in items)
  volumes:
    - name: config
      configMap:
        name: app
```

**Result:** `k exec cm-subpath -n app -- ls /etc/app.conf /etc/passwd` lists both: the new file and one from the image.

**Fails when:** `subPath` doesn't match a key. You get an empty directory called `/etc/app.conf`, or a `not a directory` start error if the image already has a file there.

**Doesn't do:** ⚠️ follow edits, ever. Recreate the pod to pick up a change.

### Lock it with `immutable`

Use it to rule out accidental edits, or on clusters with thousands of mounts: the kubelet stops watching the ConfigMap, which cuts apiserver load.

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-v1             # a version in the name makes replacing it easier
  namespace: app
data:
  MODE: prod
immutable: true            # top level, beside data
```

**Result:** pods use it like any other ConfigMap, but changing `data` is rejected with `field is immutable when immutable is set`.

**Doesn't do:** switch off again. Delete and recreate the ConfigMap, then recreate its pods, or create `app-v2` and point the Deployment at it.

### Commands

Save the four pods above as `cm-pods.yaml`, separated by `---`.

```bash
k create cm app --from-literal=MODE=prod --from-literal=RETRIES=3 --from-file=app.conf -n app $do > cm.yaml
vim cm.yaml                                                 # add what the flags can't set, e.g. immutable
k apply -f cm.yaml -f cm-pods.yaml
k get po -n app                                             # all four Running
k describe cm app -n app                                    # every key with its value
k get cm app -n app -o jsonpath='{.data.app\.conf}'         # one key; escape the dot
k explain pod.spec.volumes.configMap                        # field names, if you forget them

k patch cm app -n app --type=merge -p '{"data":{"MODE":"dev","app.conf":"log_level=debug\n"}}'   # or: k edit cm app -n app
k exec cm-one-key -n app -- printenv APP_MODE               # still prod: env is fixed at start
k exec cm-files -n app -- cat /etc/app/app.conf             # log_level=debug after about a minute
k exec cm-subpath -n app -- cat /etc/app.conf               # still log_level=info, and it stays that way
k get po cm-one-key -n app -o yaml | k replace --force -f - # recreate a bare pod: printenv now says dev
# k rollout restart deploy/web -n app                       # the same for a Deployment

# update from a changed app.conf (plain create says AlreadyExists); pass every key: apply removes the ones you leave out
k create cm app --from-literal=MODE=dev --from-literal=RETRIES=3 --from-file=app.conf -n app $do | k apply -f -
k delete po cm-one-key cm-all-keys cm-files cm-subpath -n app $now
k delete cm app -n app                                      # running pods keep their values; new ones can't start
```

| Field | Gives you | Follows edits | ConfigMap missing |
|---|---|---|---|
| `env[].valueFrom.configMapKeyRef` | one key, renamed if you like | no | `CreateContainerConfigError` |
| `envFrom[].configMapRef` | every key, same names | no | `CreateContainerConfigError` |
| `volumes[].configMap` | one file per key, or those in `items` | yes, within about a minute | `ContainerCreating` + `FailedMount` |
| `volumeMounts[].subPath` | one file inside an existing directory | never | `ContainerCreating` + `FailedMount` |

## Secret

- Like a ConfigMap, but values in `data` are base64-**encoded, not encrypted**. Anyone who can read the Secret, or create a pod in its namespace, can read it.
- `stringData` takes plain text; the apiserver encodes it into `data` on write.
- etcd stores Secrets unencrypted unless the apiserver runs with `--encryption-provider-config` (an `EncryptionConfiguration`). Existing Secrets are encrypted only after a rewrite.
- Types you create imperatively: `generic`, `tls`, `docker-registry`. A pod pulls from a private registry with `spec.imagePullSecrets`, or via its ServiceAccount.
- ⚠️ Pasting plain text into `data:` gets rejected or decodes to garbage. Use `stringData`.

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: db
  namespace: app
type: Opaque
stringData:
  USER: app
  PASS: s3cr3t
```

```bash
k create secret generic db --from-literal=USER=app --from-literal=PASS=s3cr3t -n app
k create secret generic db --from-literal=PASS=x -n app $do > secret.yaml
k create secret tls web-tls --cert=tls.crt --key=tls.key -n app
k create secret docker-registry regcred --docker-server=r.io --docker-username=u --docker-password=p -n app
k get secret db -n app -o jsonpath='{.data.PASS}' | base64 -d     # decode
k get secrets -A -o json | k replace -f -                         # rewrite all, e.g. after enabling encryption at rest
k delete secret db -n app
```

Mount as files with tight permissions, and pull with a registry secret:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secret-demo
  namespace: app
spec:
  imagePullSecrets:
    - name: regcred
  containers:
    - name: app
      image: nginx
      env:
        - name: DB_PASS
          valueFrom:
            secretKeyRef:
              name: db
              key: PASS
      volumeMounts:
        - name: creds
          mountPath: /etc/creds
          readOnly: true
  volumes:
    - name: creds
      secret:
        secretName: db
        defaultMode: 0400         # octal: owner read-only
```

## Probes

- **Liveness** failure: the kubelet **restarts** the container. **Readiness** failure: the pod leaves Service endpoints, no restart. **Startup**: holds off the other two until it succeeds; failure restarts the container.
- Mechanisms: `httpGet`, `tcpSocket`, `exec`, `grpc`. Timing: `initialDelaySeconds`, `periodSeconds` (10), `timeoutSeconds` (1), `failureThreshold` (3), `successThreshold` (must be 1 for liveness and startup).
- A slow-booting app: add a `startupProbe` with `failureThreshold × periodSeconds` ≥ the boot time, instead of inflating liveness `initialDelaySeconds`.
- ⚠️ "Restart when unhealthy" is **liveness**; readiness never restarts anything.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web-probes
  namespace: app
spec:
  containers:
    - name: web
      image: nginx:1.27
      startupProbe:
        httpGet:
          path: /
          port: 80
        failureThreshold: 30      # 30 × 5s = up to 150s to boot
        periodSeconds: 5
      livenessProbe:
        httpGet:
          path: /
          port: 80
        periodSeconds: 10
      readinessProbe:
        tcpSocket:
          port: 80
```

```bash
k run web-probes --image=nginx:1.27 -n app $do > web.yaml        # probes have no flags: add them by hand
k explain pod.spec.containers.livenessProbe
k apply -f web.yaml
k get po web-probes -n app -w                                     # READY 0/1 → 1/1
k describe po web-probes -n app | sed -n '/Events/,$p'            # "Liveness probe failed: …"
k get endpointslices -l kubernetes.io/service-name=web -n app     # readiness decides what's listed
```

## Resources and QoS

- The scheduler places pods by **requests**. cgroups enforce **limits**: over the CPU limit → throttled; over the memory limit → **OOMKilled** (exit code 137).
- QoS: **Guaranteed** = every container has CPU and memory requests equal to limits (limits alone also work; requests default to them). **Burstable** = something set, not Guaranteed. **BestEffort** = nothing set, evicted first.
- Units: `500m` = 0.5 CPU; `128Mi` (mebibytes) ≠ `128M` (megabytes).
- ⚠️ `128m` memory means 0.128 bytes, a classic typo.
- A running pod's resources change in place only through the `resize` subresource (stable since v1.35, checked on kubernetes.io 2026-12-14); a plain edit is rejected.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: sized
  namespace: app
spec:
  containers:
    - name: app
      image: nginx:1.27
      resources:
        requests:
          cpu: 100m
          memory: 128Mi
        limits:
          cpu: 200m
          memory: 256Mi
```

```bash
k set resources deploy/web --requests=cpu=100m,memory=64Mi -n app                    # every container
k set resources deploy/web -c nginx --requests=cpu=100m,memory=128Mi --limits=cpu=200m,memory=256Mi -n app
k get po sized -n app -o jsonpath='{.status.qosClass}'
k patch po sized -n app --subresource resize --patch '{"spec":{"containers":[{"name":"app","resources":{"requests":{"cpu":"150m"}}}]}}'   # in place
k describe po sized -n app | grep -A3 'Last State'                                   # Reason: OOMKilled, Exit Code: 137
k top po -n app                                                                      # needs metrics-server (topic 03)
```

## LimitRange and ResourceQuota

- **LimitRange**: per container or pod in a namespace. Sets default requests/limits and enforces min, max and ratio.
- **ResourceQuota**: caps namespace **totals** (`requests.cpu`, `limits.memory`, `pods`, `count/deployments.apps`, …).
- With a quota on `requests.*` or `limits.*`, a pod that doesn't declare them is **rejected**, unless a LimitRange supplies defaults.
- ⚠️ A blocked Deployment shows no pod errors: the `FailedCreate … exceeded quota` events are on its **ReplicaSet**.

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: defaults
  namespace: capped
spec:
  limits:
    - type: Container
      defaultRequest:
        cpu: 100m
        memory: 128Mi
      default:                    # default limits
        cpu: 500m
        memory: 256Mi
```

```bash
k create ns capped
k create quota q1 --hard=pods=5,requests.cpu=1,limits.memory=2Gi -n capped
k create quota q1 --hard=pods=5,requests.cpu=1 -n capped $do > quota.yaml
k describe quota -n capped                                  # used vs hard
k describe limitrange -n capped
k describe rs -n capped                                     # FailedCreate events land here
k delete quota q1 -n capped
```

## Init and sidecar containers

- Init containers run **one at a time, each to completion**, before the app containers. Pod status: `Init:0/2`, `Init:Error`, `Init:CrashLoopBackOff`.
- A **native sidecar** is an init container with `restartPolicy: Always`: it starts before the app, runs alongside it, and stops after it (which matters for Jobs).
- Logs of an init container need `-c <name>`.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web-with-helpers
  namespace: app
spec:
  initContainers:
    - name: wait-db
      image: busybox:1.36
      command: ["sh", "-c", "until nslookup db; do sleep 2; done"]
    - name: log-shipper           # native sidecar
      image: busybox:1.36
      restartPolicy: Always
      command: ["sh", "-c", "tail -F /logs/app.log"]
      volumeMounts:
        - name: logs
          mountPath: /logs
  containers:
    - name: app
      image: nginx:1.27
      volumeMounts:
        - name: logs
          mountPath: /logs
  volumes:
    - name: logs
      emptyDir: {}
```

```bash
k run web-with-helpers --image=nginx:1.27 -n app $do > helpers.yaml   # add initContainers by hand
k apply -f helpers.yaml
k get po web-with-helpers -n app -w                                   # Init:0/2 until Service db exists
k logs web-with-helpers -c wait-db -n app
k describe po web-with-helpers -n app | sed -n '/Init Containers/,/Containers:/p'
```

## Multi-container pods

- Containers in a pod share the network namespace: they talk on `localhost:<port>` and can't both bind the same port.
- Share files through a volume (`emptyDir`) mounted into each container.
- `-c` picks the container for `logs` and `exec`; without it kubectl uses the `kubectl.kubernetes.io/default-container` annotation or the first container.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: duo
  namespace: app
spec:
  containers:
    - name: nginx
      image: nginx:1.27
    - name: poller
      image: busybox:1.36
      command: ["sh", "-c", "while true; do wget -qO- localhost; sleep 5; done"]
```

```bash
k apply -f duo.yaml                                                   # the manifest above
k get po duo -n app -o jsonpath='{.spec.containers[*].name}'          # container names don't Tab-complete
k logs duo -c poller -n app
k exec -it duo -c nginx -n app -- sh
```

## Putting it together

The `full` pod: every section above in one manifest, to keep as a reference skeleton.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: full
  namespace: app
spec:
  initContainers:
    - name: wait-db
      image: busybox:1.36
      command: ["sh", "-c", "until nslookup db; do sleep 2; done"]
    - name: log-shipper           # native sidecar
      image: busybox:1.36
      restartPolicy: Always
      command: ["sh", "-c", "tail -F /logs/app.log"]
      volumeMounts:
        - name: logs
          mountPath: /logs
  containers:
    - name: app
      image: nginx:1.27
      envFrom:
        - configMapRef:
            name: app
      env:
        - name: DB_PASS
          valueFrom:
            secretKeyRef:
              name: db
              key: PASS
        - name: POD_NAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
      resources:
        requests:
          cpu: 100m
          memory: 128Mi
        limits:
          cpu: 200m
          memory: 256Mi
      startupProbe:
        httpGet:
          path: /
          port: 80
        failureThreshold: 30
        periodSeconds: 5
      livenessProbe:
        httpGet:
          path: /
          port: 80
        periodSeconds: 10
      readinessProbe:
        tcpSocket:
          port: 80
      volumeMounts:
        - name: cfg
          mountPath: /etc/app
          readOnly: true
        - name: logs
          mountPath: /logs
  volumes:
    - name: cfg
      configMap:
        name: app
    - name: logs
      emptyDir: {}
```

## Lab: build (~60 min)

1. **ConfigMap propagation.** Create cm `app` with `MODE=v1`. Run a deployment that consumes it both via `envFrom` and as a volume at `/etc/app`. Change it to `MODE=v2`, wait 90s, compare, then `k rollout restart` and compare again.
   **Verify:** before the restart, `k exec deploy/<name> -n app -- env | grep MODE` → `MODE=v1` while `k exec deploy/<name> -n app -- cat /etc/app/MODE` → `v2`; after it, both say `v2`.
2. **Secrets.** Create `db` imperatively, decode it, and mount it as a file with `defaultMode: 0400`.
   **Verify:** `k exec secret-demo -n app -- ls -lL /etc/creds` → `-r--------` on each key (`-L` follows the symlinks).
3. **Probes.** Deploy nginx with a readiness probe on `/ready` (which doesn't exist) and a Service in front. Then fix the path to `/`.
   **Verify:** first `READY 0/1` and `k get endpointslices -l kubernetes.io/service-name=<svc> -n app` lists no ready endpoint; after the fix, `1/1` and the endpoint appears.
4. **QoS.** Create three pods for Guaranteed, Burstable and BestEffort.
   **Verify:** `k get po -n app -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass` shows all three classes.
5. **OOM.** `k run oom --image=polinux/stress -n app $do --command -- stress --vm 1 --vm-bytes 200M > oom.yaml`, add `resources.limits.memory: 64Mi` (`k run` no longer has a `--limits` flag), and apply.
   **Verify:** `k get po oom -n app` → `OOMKilled` then `CrashLoopBackOff`; `describe` shows `Exit Code: 137`.
6. **Quota and LimitRange.** In ns `capped`, add a quota with `requests.cpu=500m,pods=3`. Create a deploy with 5 replicas and no requests, and find the error. Add the LimitRange above (default request `100m`).
   **Verify:** before the LimitRange, `k describe rs -n capped` shows `FailedCreate … must specify requests.cpu`; after it, `k get po -n capped` → 3 pods (the `pods=3` cap).
7. **Init and sidecar.** Apply the `full` skeleton (create cm `app` and secret `db` first). Create a Service `db` (any selector) to release `wait-db`.
   **Verify:** `Init:0/2` until the Service exists, then `k get po full -n app` → `Running`, and `k describe po full -n app` lists `log-shipper` under Init Containers as `Running`.

## Lab: break/fix (~45 min)

| # | Inject | Symptom |
|---|---|---|
| B1 | a pod with `configMapKeyRef` to a missing key | `CreateContainerConfigError` |
| B2 | a pod mounting secret `nope` | stuck in `ContainerCreating`; Events: `MountVolume.SetUp failed … secret "nope" not found` |
| B3 | liveness `httpGet` on port 8080 for nginx (which listens on 80) | restart count climbs, Events: `Liveness probe failed: connection refused` |
| B4 | `memory: 128m` typo in limits | pod fails to start, or is OOMKilled instantly |
| B5 | quota `pods=2`, scale a deploy to 4 | 2 pods only, no pod errors |
| B6 | init container `command: ["false"]` | `Init:CrashLoopBackOff` |
| B7 | an image from a private registry without `imagePullSecrets` | `ErrImagePull`, `401`/`unauthorized` in Events |

<details><summary>B1 fix</summary>

The key isn't in the ConfigMap. → add the key, or set `optional: true` on the ref → verify the pod reaches `Running`.
</details>

<details><summary>B2 fix</summary>

The kubelet can't mount a missing Secret. → create secret `nope` (or fix the name) → verify the pod leaves `ContainerCreating`.
</details>

<details><summary>B3 fix</summary>

The probe targets a port nothing listens on, so the kubelet keeps restarting the container. → set the probe port to 80 → verify the restart count stops climbing.
</details>

<details><summary>B4 fix</summary>

`128m` is 0.128 bytes. → use `128Mi` → verify `k get po` shows `Running` and no `OOMKilled`.
</details>

<details><summary>B5 fix</summary>

The ReplicaSet can't create more pods: `k describe rs -n <ns>` shows `exceeded quota`. → raise the quota or scale down → verify `k get deploy` READY matches the replicas.
</details>

<details><summary>B6 fix</summary>

The init container exits 1, so the app never starts. → `k logs <pod> -c <init> -n <ns>`, then fix the command → verify the pod passes `Init:1/1`.
</details>

<details><summary>B7 fix</summary>

The registry needs credentials. → `k create secret docker-registry regcred … -n <ns>` and add `imagePullSecrets` to the pod (or its ServiceAccount) → verify the image pulls.
</details>

## Edge cases that cost points
- ⚠️ `subPath` mounts **never** pick up cm or secret updates.
- `envFrom` imports `app.conf` as a variable with that name (v1.34 and later; docs checked 2026-12-22, not tested on the lab). The shell can't expand it, so an app that needs the file needs a volume. Older notes say such keys are skipped; that no longer applies.
- Pasting plain text (not base64) into a Secret's `data:` gets it rejected or decoded to garbage. Use `stringData`.
- ⚠️ A readiness probe never restarts anything. If the task says "restart when unhealthy", that's **liveness**.
- `k set resources` with no `-c` changes every container in the template.
- A quota on `limits.*` also forces every new pod to declare limits.

## Quiz

Pass mark 80% (11/14). ⏱ items: target 5 min each. Run the items in order: item 1 creates ns `quiz2`, later items build on it, and the quota item runs last. Open each answer only after you've tried.

**1.** ⏱ In a new ns `quiz2`, create cm `web-cfg` with `index.html` = `hello` and mount it so nginx serves it at `/`. Verify with a request from a temp pod.

<details><summary>Answer</summary>

```bash
k create ns quiz2
k create cm web-cfg --from-literal=index.html=hello -n quiz2
k create deploy web --image=nginx -n quiz2 $do > web.yaml
vim web.yaml      # container: volumeMounts → name html, mountPath /usr/share/nginx/html
                  # pod spec:  volumes → name html, configMap.name web-cfg
k apply -f web.yaml && k expose deploy web --port=80 -n quiz2
k run t --rm -it --restart=Never --image=busybox:1.36 -n quiz2 -- wget -qO- web     # hello
```
→ [ConfigMap](#configmap)
</details>

**2.** You change `web-cfg` to `bye`. After a minute `web` serves `bye`, but another deployment that reads the same cm through `envFrom` still has the old value. Why, and what do you run?

<details><summary>Answer</summary>

Env vars are fixed at container start; only volume mounts are synced. `k rollout restart deploy/<name> -n quiz2`. → [ConfigMap](#configmap)
</details>

**3.** ⏱ Create secret `api-key` with `KEY=abc123` and expose it to deployment `api` (image `nginx`) as env var `API_KEY`. Verify with `k exec`.

<details><summary>Answer</summary>

```bash
k create secret generic api-key --from-literal=KEY=abc123 -n quiz2
k create deploy api --image=nginx -n quiz2
k set env deploy/api --from=secret/api-key --prefix=API_ -n quiz2    # gives API_KEY
k exec deploy/api -n quiz2 -- printenv API_KEY
```
Or add an `env` entry with `valueFrom.secretKeyRef` (`name: api-key`, `key: KEY`) by hand. → [Secret](#secret), [Environment variables](#environment-variables-and-the-downward-api)
</details>

**4.** ⏱ Add a liveness probe to deploy `api`: HTTP GET `/` on port 80, every 5s, failing after 2 attempts.

<details><summary>Answer</summary>

`k edit deploy api -n quiz2` and add under the container:

```yaml
livenessProbe:
  httpGet:
    path: /
    port: 80
  periodSeconds: 5
  failureThreshold: 2
```
→ [Probes](#probes)
</details>

**5.** A teammate's pod in `quiz2` fails its readiness probe and they're waiting for it to restart. What actually happens, and how do you show it?

<details><summary>Answer</summary>

No restart: the pod is only removed from Service endpoints (`READY 0/1`, restart count unchanged). `k get endpointslices -l kubernetes.io/service-name=<svc> -n quiz2` shows it not ready. → [Probes](#probes)
</details>

**6.** ⏱ Make every container in deploy `api` request `50m` CPU and `64Mi` memory, with limits of `100m` and `128Mi`. What QoS class results?

<details><summary>Answer</summary>

```bash
k set resources deploy/api -n quiz2 --requests=cpu=50m,memory=64Mi --limits=cpu=100m,memory=128Mi
```
**Burstable** (requests ≠ limits). → [Resources and QoS](#resources-and-qos)
</details>

**7.** A pod sets only `limits` (`cpu: 1`, `memory: 1Gi`) and no requests. What does `.status.qosClass` say, and why?

<details><summary>Answer</summary>

**Guaranteed**: requests default to the limits, so they're equal. → [Resources and QoS](#resources-and-qos)
</details>

**8.** A container keeps restarting and `describe` shows `Last State: Terminated`. Which reason and exit code mean it hit its memory limit, and what are the two fixes?

<details><summary>Answer</summary>

`OOMKilled`, exit code **137**. Raise `limits.memory`, or fix the app's memory use. → [Resources and QoS](#resources-and-qos)
</details>

**9.** ⏱ Setup: `k create secret generic db --from-literal=PASS=hunter2 -n quiz2`. Write the decoded value of key `PASS` to `/tmp/pass.txt`.

<details><summary>Answer</summary>

```bash
k get secret db -n quiz2 -o jsonpath='{.data.PASS}' | base64 -d > /tmp/pass.txt
```
→ [Secret](#secret)
</details>

**10.** ⏱ Create pod `two` in `quiz2` with an `nginx` container and a `busybox` container that runs `wget -qO- localhost` every 5s. Show the busybox logs proving it reaches nginx.

<details><summary>Answer</summary>

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: two
  namespace: quiz2
spec:
  containers:
    - name: nginx
      image: nginx
    - name: poller
      image: busybox:1.36
      command: ["sh", "-c", "while true; do wget -qO- localhost; sleep 5; done"]
```
`k logs two -c poller -n quiz2` → nginx's HTML. → [Multi-container pods](#multi-container-pods)
</details>

**11.** You need a log shipper that starts **before** the app, keeps running beside it, and stops after it. How do you declare it?

<details><summary>Answer</summary>

In `initContainers` with `restartPolicy: Always` (a native sidecar). → [Init and sidecar containers](#init-and-sidecar-containers)
</details>

**12.** A cluster with thousands of ConfigMap mounts has apiserver watch load. Which field helps, and what's the catch?

<details><summary>Answer</summary>

`immutable: true`: the kubelet stops watching those ConfigMaps. The catch: data can't change; you delete and recreate the object (and restart its pods). → [ConfigMap](#configmap)
</details>

**13.** Deployment `x` shows `0/3` and `k get po` lists no pods for it. Where do you look, and for what?

<details><summary>Answer</summary>

`k describe rs -n <ns>` (and `k get events`): the ReplicaSet's `FailedCreate` events show quota, admission or ServiceAccount errors. → [LimitRange and ResourceQuota](#limitrange-and-resourcequota)
</details>

**14.** ⏱ (Run last: this changes the namespace.) Cap `quiz2` at 4 pods and `1Gi` total memory requests, then show the quota usage. What happens to a new pod with no memory request?

<details><summary>Answer</summary>

```bash
k create quota q -n quiz2 --hard=pods=4,requests.memory=1Gi
k describe quota q -n quiz2
```
It's **rejected** at admission, unless a LimitRange supplies a default. → [LimitRange and ResourceQuota](#limitrange-and-resourcequota)
</details>

**Final cleanup:** `k delete ns quiz2`

## Done criteria
- [ ] Quiz ≥ 11/14, each ⏱ item in under 5 min
- [ ] Can predict cm propagation and QoS class without testing
- [ ] Wrote the `full` pod skeleton from memory, using only `k explain`
- [ ] Every lab step verified
- [ ] All seven break/fix cases solved
- [ ] Challenge gate passed (`cka/challenge/02-challenge.md`, ≥ 90%; written before you start it)
- [ ] Score logged in [progress.md](progress.md)
