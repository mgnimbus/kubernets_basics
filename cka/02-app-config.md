# 02 · App Config: ConfigMaps, Secrets, Probes, Resources, Multi-container

Back to: [Progress](progress.md) · [Flashcards](FLASHCARDS.md#02-app-config) · [01 Architecture](01-architecture-core-objects.md)

**Domain:** Workloads & Scheduling (15%). Resource and QoS issues also come up a lot in Troubleshooting. · **Est.:** 6h (2.5h sections + cards, 1¾h labs, 1h quiz + review, ¾h gate) · **Prereqs:** [01](01-architecture-core-objects.md)

**Docs to know:** Tasks → Configure Pods and Containers → *Configure a Pod to Use a ConfigMap*, *Configure Liveness, Readiness and Startup Probes*, *Assign Memory/CPU Resources* · Concepts → Workloads → Pods → *Sidecar Containers* / *Init Containers* · Policy → *Limit Ranges* / *Resource Quotas*

**Lab-verified:** not yet (offline checks: yq parse, `bash -n`, field names through `kubectl`, 2026-12-22). Run every block on the lab and note anything that differs.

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

An image ships with a default program and arguments. `command` and `args` replace them per container, so one image can serve several jobs, and a test pod can be kept alive.

- `command` replaces the image ENTRYPOINT; `args` replaces CMD. Setting `command` ignores both ENTRYPOINT and CMD.
- Each list item is one argument. `["sleep 3600"]` looks for a program called `sleep 3600`; write `["sleep", "3600"]`.
- No shell is involved unless you start one. Pipes, `&&`, loops and `$VAR` need `["sh", "-c", "…"]`.
- Kubernetes expands `$(VAR)` in `command`/`args`; `$VAR` is left to the shell.
- ⚠️ With `k run`, everything after `--` is **args**; `--command --` makes it the **command**.
- Neither field can change on a running pod: delete and recreate it. In a Deployment, a change rolls new pods.

| You set | What runs | Dockerfile equivalent |
|---|---|---|
| nothing | the image's ENTRYPOINT + CMD | |
| `args` | the image's ENTRYPOINT + your args | overrides `CMD` |
| `command` | your command only | overrides `ENTRYPOINT`, drops `CMD` |
| both | your command + your args | overrides both |

### Change only the arguments

Use it when the image's program is right and you want different flags.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: args-only
  namespace: app
spec:
  containers:
    - name: web
      image: nginx:1.27
      args: ["nginx-debug", "-g", "daemon off;"]   # the image's entrypoint script still runs first
```

**Result:** `k logs args-only -n app` still shows the `/docker-entrypoint.sh` lines, because the ENTRYPOINT is untouched.

**Fails when:** the task says "command" and you set `args`. The pod may even run, but a check on `.spec.containers[0].command` finds nothing.

### Replace the whole command

Use it when the image should run a different program.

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

**Result:** the pod stays `Running` for an hour. `k exec sleeper -n app -- ps` shows `sleep 3600` as PID 1.

**Fails when:** the program doesn't exist in the image. The pod goes to `RunContainerError`, then `CrashLoopBackOff`, and `describe` shows `exec: "slep": executable file not found in $PATH`.

### Run a shell line

Use it for loops, pipes, redirects or several commands in a row.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: shell-loop
  namespace: app
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c"]
      args:                        # one item: the whole script
        - |
          while true; do
            date
            sleep 5
          done
```

**Result:** `k logs shell-loop -n app` prints a date every 5 seconds.

**Fails when:** the script ends. The container exits, and with the default `restartPolicy: Always` the pod cycles through `Completed` and `CrashLoopBackOff`, even though the exit code is 0.

### Commands

```bash
k run sleeper-args --image=busybox:1.36 -n app -- sleep 3600               # sets args
k run sleeper --image=busybox:1.36 -n app $do --command -- sleep 3600 > sleeper.yaml   # sets command
k apply -f sleeper.yaml
k get po sleeper -n app -o jsonpath='{.spec.containers[0].command} {.spec.containers[0].args}'   # ["sleep","3600"] and nothing for args
k explain pod.spec.containers.command
vim sleeper.yaml                                                           # change it: apply is rejected on a running pod
k replace --force -f sleeper.yaml                                          # delete + recreate
k delete po sleeper sleeper-args -n app $now
```

## Environment variables and the downward API

Environment variables are the simplest way to configure a container. The values can be fixed text, come from a ConfigMap or Secret, or come from the pod itself (the downward API), so the app learns its own name, node or limits without calling the apiserver.

- `env[]` sets one variable per entry; `envFrom[]` imports every key of a ConfigMap or Secret.
- If both set the same name, `env` wins. Within `envFrom`, the last source wins.
- Values must be strings: quote numbers and booleans (`"8080"`, `"true"`), or the apiserver rejects the manifest.
- ⚠️ Values are fixed when the container starts. Changing them on a Deployment rolls new pods; on a bare pod you must recreate it.
- `envFrom` imports every key, including file keys such as `app.conf`: variable names may use any printable ASCII character except `=` (stable since v1.34; kubernetes.io for v1.37, checked 2026-12-22; not tested on the lab). ⚠️ A shell can't read `$app.conf`, so mount file keys as a volume.

This section covers fixed values and pod facts. For the other sources, see [ConfigMap](#configmap) and [Secret](#secret).

### Fixed values, and values built from others

Use it for settings that belong to this one workload.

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
      command: ["sh", "-c", "echo $GREETING; sleep 3600"]
      env:
        - name: STAGE
          value: "dev"
        - name: GREETING
          value: "hello from $(STAGE)"   # $(…) sees only variables defined above it
```

**Result:** `k logs env-demo -n app` prints `hello from dev`.

**Fails when:** `STAGE` is defined below `GREETING`, or not at all. There is no error: the text `$(STAGE)` stays in the value as is. Write `$$(STAGE)` when you want that literally.

### Pod facts as variables (downward API)

Use it when the app needs its own name, namespace, node, IP or limits, e.g. for log labels.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: env-facts
  namespace: app
  labels:
    app: facts
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sleep", "3600"]
      resources:
        limits:
          memory: 64Mi
      env:
        - name: MY_POD
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        - name: MY_NODE
          valueFrom:
            fieldRef:
              fieldPath: spec.nodeName
        - name: MY_IP
          valueFrom:
            fieldRef:
              fieldPath: status.podIP
        - name: MY_APP
          valueFrom:
            fieldRef:
              fieldPath: metadata.labels['app']   # one label; annotations work the same way
        - name: MEM_LIMIT
          valueFrom:
            resourceFieldRef:                     # a container field, not a pod field
              resource: limits.memory
              divisor: 1Mi                        # leave out to get bytes
```

**Result:** `k exec env-facts -n app -- printenv MY_POD MY_NODE MY_APP MEM_LIMIT` prints `env-facts`, the node name, `facts` and `64`.

**Fails when:** the path isn't supported: the apiserver rejects the pod. The common ones are `metadata.name`, `metadata.namespace`, `metadata.uid`, `metadata.labels['<key>']`, `metadata.annotations['<key>']`, `spec.nodeName`, `spec.serviceAccountName`, `status.hostIP` and `status.podIP`. ⚠️ With no memory limit set, `limits.memory` gives the node's allocatable memory, not an empty value.

### Pod facts as files

Use it for **all** labels or annotations at once, which env can't do, or when the values must follow changes.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: facts-files
  namespace: app
  labels:
    app: facts
    tier: be
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sleep", "3600"]
      volumeMounts:
        - name: podinfo
          mountPath: /etc/podinfo
          readOnly: true
  volumes:
    - name: podinfo
      downwardAPI:
        items:
          - path: labels             # file name under mountPath
            fieldRef:
              fieldPath: metadata.labels
```

**Result:** `k exec facts-files -n app -- cat /etc/podinfo/labels` prints `app="facts"` and `tier="be"`. After `k label po facts-files tier=fe --overwrite -n app`, the file follows within about a minute.

**Doesn't do:** node name or pod IP. `spec.nodeName` and `status.podIP` work only as environment variables.

### Commands

```bash
k run env-run --image=nginx:1.27 --env="APP_COLOR=blue" --env="LOG=info" -n app   # one --env per variable
k run env-run --image=nginx:1.27 --env="APP_COLOR=blue" -n app $do > env.yaml     # then add valueFrom by hand
k explain pod.spec.containers.env.valueFrom

k create deploy web --image=nginx:1.27 -n app
k set env deploy/web LOG=debug -n app                         # triggers a rollout
k set env deploy/web --from=configmap/app -n app              # one env entry per key; app.conf becomes APP_CONF
k set env deploy/web --from=secret/db --keys=PASS --prefix=DB_ -n app   # only PASS, as DB_PASS
k set env deploy/web --list -n app                            # what's set, including the refs
k set env deploy/web LOG- -n app                              # remove one (note the trailing -)
k exec deploy/web -n app -- printenv                          # what the container really has
```

| Source | Field | Gives you |
|---|---|---|
| fixed text | `env[].value` | one string |
| ConfigMap or Secret key | `env[].valueFrom.configMapKeyRef` / `secretKeyRef` | one key |
| pod field | `env[].valueFrom.fieldRef` | name, namespace, node, IPs, one label |
| container resources | `env[].valueFrom.resourceFieldRef` | requests or limits |
| whole ConfigMap or Secret | `envFrom[].configMapRef` / `secretRef` | every key |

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

**Doesn't do:** switch off again. The clean way to change it is a new name: create `app-v2` and point the Deployment at it. If the name must stay, delete and recreate the ConfigMap, then recreate its pods. Scale to 0 first, because a node that still runs an old pod may hand out its cached copy (not tested on the lab).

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

A Secret holds small sensitive values: passwords, tokens, TLS keys, registry logins. Pods use it almost exactly like a ConfigMap, but it's a separate kind, so you can restrict it with RBAC and keep it out of ordinary config.

- ⚠️ Values in `data` are base64-**encoded, not encrypted**. Anyone who can read the Secret, or create a pod in its namespace, can read it.
- `stringData` takes plain text; the apiserver encodes it into `data` on write. `k get -o yaml` only ever shows `data`.
- etcd stores Secrets unencrypted unless the apiserver runs with `--encryption-provider-config` (an `EncryptionConfiguration`). Existing Secrets are encrypted only after a rewrite.
- Same limits as a ConfigMap: same namespace as the pod, 1 MiB, env vars fixed at start, volumes updated within about a minute, `subPath` never. `immutable: true` works too.
- `type` can't be changed after creation: delete and recreate.

| `k create secret …` | `type` | Keys it makes |
|---|---|---|
| `generic` | `Opaque` | the ones you name |
| `tls` | `kubernetes.io/tls` | `tls.crt`, `tls.key` |
| `docker-registry` | `kubernetes.io/dockerconfigjson` | `.dockerconfigjson` |

### Create it from a manifest

Use `stringData`, so you don't have to encode anything. The subsections below use this one:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: db
  namespace: app
type: Opaque
stringData:                  # plain text; becomes base64 under data
  USER: app
  PASS: s3cr3t
```

**Result:** `k get secret db -n app -o yaml` shows `data.PASS: czNjcjN0`, and `k describe secret db -n app` shows only sizes (`PASS:  6 bytes`).

**Fails when:** you paste plain text under `data:`. It's rejected with `illegal base64 data`, or, if the text happens to be valid base64, it decodes to garbage. ⚠️ If you encode by hand, use `echo -n`: plain `echo` adds a newline, and the password no longer matches.

### As environment variables

Use it when the app reads its credentials from the environment.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secret-env
  namespace: app
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sleep", "3600"]
      env:
        - name: DB_PASS              # one key, renamed
          valueFrom:
            secretKeyRef:
              name: db
              key: PASS
      envFrom:
        - secretRef:                 # every key: USER and PASS
            name: db
```

**Result:** `k exec secret-env -n app -- printenv DB_PASS USER` prints `s3cr3t` and `app`, already decoded.

**Fails when:** the Secret or key is missing: `CreateContainerConfigError`, with `secret "db" not found` in the events. ⚠️ The field names differ from a ConfigMap's: `secretKeyRef` and `secretRef`.

### As files

Use it for keys and certificates, for tight file permissions, or when the value must follow a rotation.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secret-demo
  namespace: app
spec:
  containers:
    - name: app
      image: nginx:1.27
      volumeMounts:
        - name: creds
          mountPath: /etc/creds
          readOnly: true
  volumes:
    - name: creds
      secret:
        secretName: db            # secretName here, not name
        defaultMode: 0400         # octal: owner read-only
```

**Result:** `k exec secret-demo -n app -- cat /etc/creds/PASS` prints `s3cr3t`. `ls -lL /etc/creds` shows `-r--------` on each file (`-L` follows the symlinks Kubernetes uses).

**Fails when:** the Secret is missing: the pod stays in `ContainerCreating` with a `FailedMount` event. With `0400`, a container running as a non-root user gets `Permission denied`.

### To pull from a private registry

Use it when the image needs a login. The Secret must be of type `docker-registry` and in the pod's namespace.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: private-app
  namespace: app
spec:
  imagePullSecrets:               # pod level, beside containers
    - name: regcred
  containers:
    - name: app
      image: r.io/team/app:1.0    # placeholder: your private image
```

**Result:** the kubelet logs in with `regcred` and the pod starts. To cover every new pod that uses a ServiceAccount, put it there instead: `k patch sa default -n app -p '{"imagePullSecrets":[{"name":"regcred"}]}'`.

**Fails when:** the Secret is missing, wrong, or made for another server name. All three look the same: `ErrImagePull`, then `ImagePullBackOff`, with `unauthorized` or `pull access denied` in the events.

### Commands

```bash
k create secret generic db --from-literal=USER=app --from-literal=PASS=s3cr3t -n app
k create secret generic db --from-literal=USER=app --from-literal=PASS=s3cr3t -n app $do > secret.yaml   # already base64 under data
k create secret generic ssh-key --from-file=id_ed25519 -n app        # --from-file and --from-env-file work as for a ConfigMap
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=web.example.com" -keyout tls.key -out tls.crt   # a test certificate
k create secret tls web-tls --cert=tls.crt --key=tls.key -n app
k create secret docker-registry regcred --docker-server=r.io --docker-username=u --docker-password=p -n app

k get secret db -n app -o jsonpath='{.data.PASS}' | base64 -d        # decode one key
k patch secret db -n app -p '{"stringData":{"PASS":"n3w"}}'          # change it without encoding
k exec secret-demo -n app -- cat /etc/creds/PASS                     # n3w after about a minute; secret-env keeps the old one
k get secrets -A -o json | k replace -f -                            # rewrite all, e.g. after enabling encryption at rest
k delete secret db web-tls regcred ssh-key -n app
```

| Where | ConfigMap field | Secret field |
|---|---|---|
| one key as env | `configMapKeyRef` | `secretKeyRef` |
| all keys as env | `configMapRef` | `secretRef` |
| volume | `configMap.name` | `secret.secretName` |

## Probes

A running process isn't always a working app: it can hang, or need a minute to load. Probes let the kubelet ask the app itself, then restart it or keep traffic away.

- **Liveness** failure: the kubelet **restarts** the container. **Readiness** failure: the pod leaves Service endpoints, no restart. **Startup**: holds off the other two until it succeeds; failure restarts the container.
- Mechanisms: `httpGet` (any status 200–399 passes), `tcpSocket` (the port opens), `exec` (exit code 0), `grpc`.
- Timing defaults: `initialDelaySeconds` 0, `periodSeconds` 10, `timeoutSeconds` 1, `failureThreshold` 3, `successThreshold` 1 (must be 1 for liveness and startup).
- Without probes, a container counts as healthy and ready as soon as its process runs.
- Probes are set per container. The pod is `READY` only when every container is ready.
- ⚠️ "Restart when unhealthy" is **liveness**; readiness never restarts anything.

### All three on one container

This is the usual shape for a web app. Startup and liveness check the same thing; readiness decides about traffic.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web-probes
  namespace: app
  labels:
    app: web-probes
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

**Result:** `READY` goes from `0/1` to `1/1` within a few seconds, and `RESTARTS` stays 0.

**Fails when:**

| Failing probe | `k get po` shows | Event |
|---|---|---|
| liveness | `RESTARTS` climbs, then `CrashLoopBackOff` | `Liveness probe failed: …`, then `Container web failed liveness probe, will be restarted` |
| readiness | `Running`, `READY 0/1`, no restarts | `Readiness probe failed: HTTP probe failed with statuscode: 404` |
| startup | restarts after `failureThreshold × periodSeconds` | `Startup probe failed: …` |

`connection refused` in the event means nothing listens on that port; a status code means the port is right and the path is wrong.

### A command as the check

Use `exec` when the app has no port, or health is a file or a CLI call. This pod breaks itself after 30 seconds:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: live-exec
  namespace: app
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "touch /tmp/ok; sleep 30; rm /tmp/ok; sleep 600"]
      livenessProbe:
        exec:
          command: ["cat", "/tmp/ok"]    # exit 0 = healthy
        initialDelaySeconds: 5
        periodSeconds: 5
```

**Result:** healthy for 30 seconds. Then three failed checks (about 15 seconds) and a restart, which can take another 30 seconds because a shell running as PID 1 ignores SIGTERM. `RESTARTS` goes up each round.

**Fails when:** the command isn't in the image. The probe fails every time, so a healthy app gets restarted.

### A slow-booting app

Add a `startupProbe` with `failureThreshold × periodSeconds` at least as long as the worst boot time. Raising liveness `initialDelaySeconds` instead delays the check after every restart, and still kills a boot that takes longer than you guessed.

### Commands

```bash
k run web-probes --image=nginx:1.27 -l app=web-probes -n app $do > web.yaml   # probes have no flags: add them by hand
k explain pod.spec.containers.livenessProbe
k apply -f web.yaml
k get po web-probes -n app -w                                     # READY 0/1 → 1/1
k expose po web-probes --port=80 -n app
k get endpointslices -l kubernetes.io/service-name=web-probes -n app   # readiness decides what's listed
k describe po web-probes -n app | sed -n '/Events/,$p'            # "Liveness probe failed: …"
k get po web-probes -n app -o jsonpath='{.status.containerStatuses[0].restartCount}'
k edit deploy web -n app                                          # on a Deployment, add or fix a probe in place
k replace --force -f web.yaml                                     # on a bare pod, probes can't be edited: recreate it
k delete po/web-probes svc/web-probes po/live-exec -n app
```

## Resources and QoS

Requests tell the scheduler how much room a container needs; limits cap what it may use at runtime. Without them, one container can starve a whole node.

- The scheduler places pods by **requests**, not by real usage. cgroups enforce **limits**: over the CPU limit → throttled; over the memory limit → **OOMKilled** (exit code 137).
- Units: `500m` = 0.5 CPU; `128Mi` (mebibytes) ≠ `128M` (megabytes). ⚠️ `128m` memory means 0.128 bytes, a classic typo.
- Limits without requests: the requests are set equal to the limits. Requests without limits: no cap.
- Set them per container; the scheduler adds them up for the pod. `spec.resources` for the whole pod also exists (beta, on by default since v1.34).
- QoS class is worked out from these fields when the pod is created and never changes afterwards.

### Requests and limits on a container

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

**Result:** `k describe no <node>` lists the pod under `Non-terminated Pods` with `100m` and `128Mi`, and its share is taken from the node's `Allocatable`.

**Fails when:**

| Mistake | What you see |
|---|---|
| requests bigger than any node's free room | `Pending`, event `FailedScheduling … Insufficient cpu` (or `memory`) |
| memory use above the limit | `OOMKilled`, exit code 137, then `CrashLoopBackOff` |
| CPU use above the limit | nothing in kubectl: the app is just slow |
| request larger than limit | rejected: `must be less than or equal to cpu limit` |

### The three QoS classes

QoS decides who is evicted first when a node runs out of memory. You don't set it; you get it from the resources.

| Class | Condition | Evicted |
|---|---|---|
| `Guaranteed` | every container has CPU **and** memory limits, with requests equal to them (or left out) | last |
| `Burstable` | something is set, but not Guaranteed | second |
| `BestEffort` | nothing set on any container | first |

The `sized` pod above is `Burstable`. This one is `Guaranteed`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: guaranteed
  namespace: app
spec:
  containers:
    - name: app
      image: nginx:1.27
      resources:
        limits:                  # no requests: they default to these values
          cpu: 200m
          memory: 128Mi
```

**Result:** `k get po guaranteed -n app -o jsonpath='{.status.qosClass}'` prints `Guaranteed`. A pod from plain `k run` prints `BestEffort`.

**Fails when:** one container out of several has no limits, or only memory is set. The whole pod drops to `Burstable`.

### Resize a running pod

Use it to change CPU or memory without recreating the pod. It works only through the `resize` subresource (stable since v1.35; kubernetes.io, checked 2026-12-22).

```bash
k patch po sized -n app --subresource resize --patch '{"spec":{"containers":[{"name":"app","resources":{"requests":{"cpu":"150m"}}}]}}'
k get po sized -n app -o jsonpath='{.spec.containers[0].resources.requests.cpu} {.status.containerStatuses[0].restartCount}'   # 150m 0
```

**Result:** the new value applies with no restart, unless the container sets a `resizePolicy` of `RestartContainer`.

**Fails when:** you use a plain `k edit` or `k apply`, which is rejected; when the change would alter the QoS class, also rejected; or when the node has no room, which leaves a `PodResizePending` condition with reason `Deferred` or `Infeasible`. In a Deployment, change the template instead: that rolls new pods.

### Commands

```bash
k run sized --image=nginx:1.27 -n app $do > sized.yaml           # k run has no --requests/--limits any more: add them by hand
k apply -f sized.yaml
k create deploy web --image=nginx:1.27 -n app
k set resources deploy/web --requests=cpu=100m,memory=64Mi -n app                    # every container
k set resources deploy/web -c nginx --requests=cpu=100m,memory=128Mi --limits=cpu=200m,memory=256Mi -n app
k get po -n app -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass
k edit po sized -n app --subresource resize                                          # in place, in an editor
k describe no w1 | sed -n '/Allocated resources/,/Events/p'                          # requests already taken on a node
k describe po sized -n app | grep -A3 'Last State'                                   # Reason: OOMKilled, Exit Code: 137
k top po -n app                                                                      # real usage; needs metrics-server (topic 03)
```

## LimitRange and ResourceQuota

Both keep a namespace in check. A **LimitRange** acts on each container: defaults, minimum, maximum. A **ResourceQuota** caps the total for the whole namespace. They're often used together, because a quota forces every pod to declare resources and the LimitRange fills them in.

- Both are checked when a pod is created. Running pods aren't touched when you add or change one.
- With a quota on `requests.*` or `limits.*`, a pod that doesn't declare them is **rejected**, unless a LimitRange supplies defaults.
- ⚠️ A blocked Deployment shows no pod errors: the `FailedCreate … exceeded quota` events are on its **ReplicaSet**.
- `k create quota` exists; there is no generator for a LimitRange, so copy one from the docs (search "limit range").

### LimitRange: defaults and bounds per container

Use it when pods should get sane values without everyone writing them.

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: defaults
  namespace: capped
spec:
  limits:
    - type: Container             # Pod and PersistentVolumeClaim also exist
      defaultRequest:
        cpu: 100m
        memory: 128Mi
      default:                    # default limits
        cpu: 500m
        memory: 256Mi
      max:                        # optional: a higher limit is rejected
        cpu: "1"
```

**Result:** a pod created without resources gets them filled in: `k get po <pod> -n capped -o jsonpath='{.spec.containers[0].resources}'` shows `100m` requested and `500m` as the limit.

**Fails when:** a container asks for more than `max`: `maximum cpu usage per Container is 1, but limit is 2`. ⚠️ A container that sets only a request above the default limit is rejected too, because the default limit is added first: `must be less than or equal to cpu limit`.

### ResourceQuota: totals per namespace

Use it to cap how much a team or a namespace can take, in resources or in number of objects.

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: q1
  namespace: capped
spec:
  hard:
    pods: "5"
    requests.cpu: "1"
    limits.memory: 2Gi
    count/deployments.apps: "3"   # count/<resource>.<group>; core kinds have no group
```

**Result:** `k describe quota q1 -n capped` shows a `Used` and a `Hard` column per line.

**Fails when:**

| Situation | Message |
|---|---|
| a bare pod goes over the total | `exceeded quota: q1, requested: pods=1, used: pods=5, limited: pods=5` |
| a pod doesn't declare a capped resource | `failed quota: q1: must specify requests.cpu for: app` |
| a Deployment goes over it | `READY 3/5` and no failing pod; the message is in the ReplicaSet's events |

### Commands

```bash
k create ns capped
k create quota q1 --hard=pods=5,requests.cpu=1,limits.memory=2Gi -n capped
k create quota q1 --hard=pods=5,requests.cpu=1 -n capped $do > quota.yaml
k apply -f limitrange.yaml                                  # the LimitRange above
k describe quota -n capped                                  # used vs hard
k describe limitrange -n capped                             # a table of min, max and defaults
k create deploy big --image=nginx:1.27 --replicas=8 -n capped
k get deploy big -n capped                                  # READY 5/8
k describe rs -n capped                                     # FailedCreate events land here
k rollout restart deploy/big -n capped                      # after a fix: don't wait for the RS's next retry
k patch quota q1 -n capped --type=merge -p '{"spec":{"hard":{"pods":"10"}}}'   # raise it; the RS retries by itself, with a growing delay
k delete ns capped                                          # removes both with it
```

## Init and sidecar containers

Some work must happen before the app starts: wait for a database, fetch or generate files. Some must run beside it for its whole life: ship logs, refresh credentials. Both go in `initContainers`; `restartPolicy: Always` on the entry makes the difference.

- Init containers run **one at a time, in order, each to completion**, before the app containers. If one fails, it's retried and the app doesn't start.
- A **native sidecar** is an init container with `restartPolicy: Always` (stable since v1.33). It starts before the app, runs alongside it, and stops after it, so it doesn't keep a Job from finishing.
- Pod status: `Init:0/2` (none of 2 done), `Init:Error`, `Init:CrashLoopBackOff`, then `PodInitializing`, then `Running`.
- Plain init containers can't have probes; sidecars can. A sidecar counts in `READY` (`2/2`).
- ⚠️ Logs of an init container need `-c <name>`.

### Init containers: wait, then prepare files

Use it for one-time setup. The first one waits for a Service, the second writes a page that nginx serves.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web-with-helpers
  namespace: app
spec:
  initContainers:
    - name: wait-db
      image: busybox:1.28          # as in the docs, with the full name
      command: ["sh", "-c", "until nslookup db.app.svc.cluster.local; do sleep 2; done"]
    - name: make-page
      image: busybox:1.36
      command: ["sh", "-c", "echo ready > /work/index.html"]
      volumeMounts:
        - name: html
          mountPath: /work         # same volume, its own path
  containers:
    - name: app
      image: nginx:1.27
      volumeMounts:
        - name: html
          mountPath: /usr/share/nginx/html
  volumes:
    - name: html
      emptyDir: {}
```

**Result:** `Init:0/2` until a Service called `db` exists, then `Init:1/2`, `PodInitializing` and `Running`. `k exec web-with-helpers -n app -- curl -s localhost` prints `ready`.

**Fails when:** an init container exits non-zero: `Init:Error`, then `Init:CrashLoopBackOff`. With `restartPolicy: Never` on the pod, the whole pod goes to `Failed` instead of retrying. An init container that never ends leaves the pod in `Init:N/M` with no error at all; read its logs.

### Native sidecar: a helper that keeps running

Use it for a helper that must be up before the app and outlive it, such as a log shipper or proxy.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web-sidecar
  namespace: app
spec:
  initContainers:
    - name: log-shipper
      image: busybox:1.36
      restartPolicy: Always        # this line makes it a sidecar
      command: ["sh", "-c", "tail -F /logs/access.log"]
      volumeMounts:
        - name: logs
          mountPath: /logs
  containers:
    - name: app
      image: nginx:1.27
      volumeMounts:
        - name: logs
          mountPath: /var/log/nginx    # nginx writes real files here
  volumes:
    - name: logs
      emptyDir: {}
```

**Result:** `READY 2/2`. After `k exec web-sidecar -c app -n app -- curl -s localhost`, `k logs web-sidecar -c log-shipper -n app` shows the request.

**Fails when:** you forget `restartPolicy: Always`. The container is then a plain init container that never ends, and the pod stays in `Init:0/1` forever.

### Commands

```bash
k run web-with-helpers --image=nginx:1.27 -n app $do > helpers.yaml   # add initContainers by hand
k explain pod.spec.initContainers.restartPolicy
k apply -f helpers.yaml
k get po web-with-helpers -n app -w                                   # Init:0/2 until Service db exists
k logs web-with-helpers -c wait-db -n app                             # can't resolve 'db…': that's what it waits for
k create svc clusterip db --tcp=5432:5432 -n app                      # releases it; no backend needed for DNS
k describe po web-with-helpers -n app | sed -n '/Init Containers/,/^Containers:/p'   # state of each one
k delete po web-with-helpers web-sidecar -n app $now
```

## Multi-container pods

Containers that must run on the same node and share a network address or files go in one pod. If the two parts could scale separately, use two Deployments instead.

- Containers in a pod share the network namespace: they talk on `localhost:<port>` and can't both bind the same port.
- Files aren't shared by default. Mount the same volume (usually `emptyDir`) into each container.
- They start together, in no useful order. If one must be up first, make it a [native sidecar](#init-and-sidecar-containers).
- `READY 1/2` means one of two containers isn't ready. `k describe po` shows which.
- `-c` picks the container for `logs` and `exec`; without it kubectl uses the `kubectl.kubernetes.io/default-container` annotation or the first container.

### Talk over localhost

Use it for a proxy, an adapter or a poller next to the app.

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

**Result:** `READY 2/2`, and `k logs duo -c poller -n app` shows nginx's HTML every 5 seconds. No Service is involved.

**Fails when:** both containers use the same port. The second one crashes with `bind() to 0.0.0.0:80 failed (98: Address already in use)`, and the pod shows `1/2` with `CrashLoopBackOff`.

### Share files

Use it when one container produces files that another serves or ships.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: shared
  namespace: app
spec:
  containers:
    - name: writer
      image: busybox:1.36
      command: ["sh", "-c", "while true; do date > /out/index.html; sleep 5; done"]
      volumeMounts:
        - name: html
          mountPath: /out                      # each container picks its own path
    - name: web
      image: nginx:1.27
      volumeMounts:
        - name: html
          mountPath: /usr/share/nginx/html
          readOnly: true
  volumes:
    - name: html
      emptyDir: {}                             # lives as long as the pod
```

**Result:** `k exec shared -c web -n app -- curl -s localhost` prints a date that changes every 5 seconds.

**Doesn't do:** outlive the pod. A container restart keeps the `emptyDir`; deleting the pod removes it.

### Commands

```bash
k run duo --image=nginx:1.27 -n app $do > duo.yaml                    # k run makes one container: copy the entry for the second
k apply -f duo.yaml
k get po duo -n app -o jsonpath='{.spec.containers[*].name}'          # container names don't Tab-complete
k logs duo -c poller -n app
k logs duo --all-containers -n app
k exec -it duo -c nginx -n app -- sh
k get po duo -n app -o jsonpath='{range .status.containerStatuses[*]}{.name}{" ready="}{.ready}{"\n"}{end}'
k delete po duo shared -n app $now
```

## Putting it together

The `full` pod has every section above in one manifest. Keep it as a reference skeleton, and practise writing it with only `k explain` for help.

- It stays in `Init:0/2` until a Service called `db` exists. A missing ConfigMap `app` looks the same, because volumes are mounted before the init containers run: check the events for `FailedMount`.
- Without Secret `db`, the init containers finish, then the app container shows `CreateContainerConfigError`.
- Pod level: `initContainers`, `containers`, `volumes`. Container level: everything else. `unknown field` on apply usually means a field is at the wrong level or misspelled.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: full
  namespace: app
spec:
  initContainers:
    - name: wait-db
      image: busybox:1.28
      command: ["sh", "-c", "until nslookup db.app.svc.cluster.local; do sleep 2; done"]
    - name: log-shipper           # native sidecar
      image: busybox:1.36
      restartPolicy: Always
      command: ["sh", "-c", "tail -F /logs/access.log"]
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
          mountPath: /var/log/nginx
  volumes:
    - name: cfg
      configMap:
        name: app
    - name: logs
      emptyDir: {}
```

**Result:** once `app`, `db` and the Service exist, `k get po full -n app` shows `READY 2/2` (the app and the sidecar) and `Running`. `k exec full -c app -n app -- printenv MODE DB_PASS POD_NAME` prints all three values.

```bash
k apply --dry-run=server -f full.yaml     # catches misplaced and misspelled fields before anything is created
k apply -f full.yaml
k get po full -n app -w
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

Inject these in a random order. Diagnose each with the [troubleshooting ladder](troubleshooting-method.md#the-ladder): symptom → evidence → one hypothesis → smallest fix → verify. Note the rung where you found it.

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

Rung 2. The key isn't in the ConfigMap. → add the key, or set `optional: true` on the ref → verify the pod reaches `Running`.
</details>

<details><summary>B2 fix</summary>

Rung 2. The kubelet can't mount a missing Secret. → create secret `nope` (or fix the name) → verify the pod leaves `ContainerCreating`.
</details>

<details><summary>B3 fix</summary>

Rung 2. The probe targets a port nothing listens on, so the kubelet keeps restarting the container. → set the probe port to 80 → verify the restart count stops climbing.
</details>

<details><summary>B4 fix</summary>

Rung 2 or 3, depending on whether the container starts. `128m` is 0.128 bytes. → use `128Mi` → verify `k get po` shows `Running` and no `OOMKilled`.
</details>

<details><summary>B5 fix</summary>

Rung 4. The ReplicaSet can't create more pods: `k describe rs -n <ns>` shows `exceeded quota`. → raise the quota or scale down → verify `k get deploy` READY matches the replicas.
</details>

<details><summary>B6 fix</summary>

Rung 3, with `-c`. The init container exits 1, so the app never starts. → `k logs <pod> -c <init> -n <ns>`, then fix the command → verify the pod passes `Init:1/1`.
</details>

<details><summary>B7 fix</summary>

Rung 2. The registry needs credentials. → `k create secret docker-registry regcred … -n <ns>` and add `imagePullSecrets` to the pod (or its ServiceAccount) → verify the image pulls.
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

Rung 4 of the [ladder](troubleshooting-method.md#the-ladder), the owner: `k describe rs -n <ns>` (and `k get events`). The ReplicaSet's `FailedCreate` events show quota, admission or ServiceAccount errors. → [LimitRange and ResourceQuota](#limitrange-and-resourcequota)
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

### Score → action

> ⚠️ **The gate's scripts haven't run on the lab yet** (tested offline against stubbed commands only, 2026-12-22). If setup fails, or a verify command can't pass, don't count that item: run the reset script and tell a writing session.

| Score | Do this |
|---|---|
| 11–14 | Log it in [progress.md](progress.md), then sit the challenge gate (`cka/challenge/02-challenge.md`) before the next topic |
| 9–10 | Reread the section linked in each missed answer, then redo the missed items cold and timed. Take the gate once all of them pass |
| below 9 | Redo both labs, then the whole quiz |

## Done criteria
- [ ] Quiz ≥ 11/14, each ⏱ item in under 5 min
- [ ] Can predict cm propagation and QoS class without testing
- [ ] Wrote the `full` pod skeleton from memory, using only `k explain`
- [ ] Every lab step verified
- [ ] All seven break/fix cases solved
- [ ] Challenge gate passed (`cka/challenge/02-challenge.md`, ≥ 90%; sealed: open it only when you sit it)
- [ ] Score logged in [progress.md](progress.md)
