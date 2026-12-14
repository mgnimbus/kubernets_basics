# 02 · App Config: ConfigMaps, Secrets, Probes, Resources, Multi-container

**Domain:** Workloads & Scheduling (15%). Resource and QoS issues also come up a lot in Troubleshooting. **Est.:** 4h

**Prereqs:** [01](01-architecture-core-objects.md)

## Objectives
- Inject config as env vars, `envFrom` and volumes, and know which forms pick up updates.
- Create every common Secret type imperatively, and know what "base64" actually protects (nothing).
- Write liveness, readiness and startup probes and predict what each failure does.
- Set requests and limits, predict QoS class and OOM/throttle behaviour, and use LimitRange and ResourceQuota.
- Build init containers and native sidecars.

## Flashcards

<details><summary>1. Three ways to consume a ConfigMap in a pod?</summary>

A single key via `env[].valueFrom.configMapKeyRef` · all keys via `envFrom[].configMapRef` · files via `volumes[].configMap` plus a `volumeMount`.
</details>

<details><summary>2. You edit a ConfigMap. Which consumers see the change without a restart?</summary>

Only **volume mounts** (not `subPath`), and only after the kubelet sync delay (up to about a minute). Env vars and `subPath` mounts need the pod to restart: `k rollout restart deploy/x`.
</details>

<details><summary>3. Create a cm from a literal, a file, a file under a different key, and an env file?</summary>

```bash
k create cm app --from-literal=MODE=prod --from-file=app.conf --from-file=cfg=app.conf --from-env-file=app.env
```
</details>

<details><summary>4. What does `immutable: true` on a cm or secret do?</summary>

It blocks changes to the data (you have to delete and recreate the object) and lets the kubelet stop watching it, which reduces apiserver load.
</details>

<details><summary>5. Secret `data` vs `stringData`?</summary>

Values in `data` must be base64-encoded. `stringData` takes plain text, which the apiserver encodes and merges into `data` on write. Decode with `k get secret s -o jsonpath='{.data.PASS}' | base64 -d`.
</details>

<details><summary>6. Imperative commands for generic, TLS and registry secrets?</summary>

```bash
k create secret generic db --from-literal=USER=app --from-literal=PASS=s3cr3t
k create secret tls web-tls --cert=tls.crt --key=tls.key
k create secret docker-registry regcred --docker-server=r.io --docker-username=u --docker-password=p
```
</details>

<details><summary>7. Are Secrets encrypted in etcd by default?</summary>

No, they're only base64-encoded. Encryption at rest needs an `EncryptionConfiguration` file passed to the apiserver with `--encryption-provider-config`. Existing secrets are only encrypted after you rewrite them: `k get secrets -A -o json | k replace -f -`.
</details>

<details><summary>8. How does a pod pull from a private registry?</summary>

Set `spec.imagePullSecrets: [{name: regcred}]` on the pod, or attach the secret to the ServiceAccount so every pod using it gets it.
</details>

<details><summary>9. Liveness vs readiness vs startup probe: what does each failure cause?</summary>

- **Liveness** fail: the kubelet **restarts** the container.
- **Readiness** fail: the pod is **removed from Service endpoints**. No restart.
- **Startup**: liveness and readiness are held off until it succeeds. If it fails, the container is restarted.
</details>

<details><summary>10. Probe mechanisms and key timing fields?</summary>

`httpGet`, `tcpSocket`, `exec`, `grpc` · `initialDelaySeconds`, `periodSeconds` (default 10), `timeoutSeconds` (1), `failureThreshold` (3), `successThreshold` (must be 1 for liveness and startup).
</details>

<details><summary>11. A slow-booting app (up to 120s) keeps getting killed by its liveness probe. What's the clean fix?</summary>

Add a `startupProbe` with `failureThreshold × periodSeconds ≥ 120` (e.g. 30 × 5s). Don't just inflate `initialDelaySeconds` on liveness.
</details>

<details><summary>12. Requests vs limits?</summary>

The scheduler places pods based on **requests**. The kernel enforces **limits** through cgroups: going over the CPU limit means **throttling**, going over the memory limit means **OOMKilled** (exit code 137).
</details>

<details><summary>13. QoS classes and the rule for each?</summary>

- **Guaranteed**: every container sets CPU and memory requests equal to limits. Setting only limits works too, because requests default to the limits.
- **Burstable**: at least one request or limit is set, but the pod isn't Guaranteed.
- **BestEffort**: nothing is set. These pods are evicted first under node pressure.

Check with `k get po x -o jsonpath='{.status.qosClass}'`.
</details>

<details><summary>14. CPU and memory unit gotchas?</summary>

`500m` = 0.5 CPU. `128Mi` (mebibytes) is not `128M` (megabytes), and `128m` memory means 0.128 **bytes**, which is a classic typo.
</details>

<details><summary>15. LimitRange vs ResourceQuota?</summary>

A **LimitRange** works per container or pod within a namespace: it sets default requests and limits and enforces min, max and ratio. A **ResourceQuota** caps **namespace totals**: `requests.cpu`, `limits.memory`, `pods`, `count/deployments.apps`, and so on.
</details>

<details><summary>16. A namespace has a ResourceQuota on `requests.cpu`. You create a pod with no requests. What happens?</summary>

It's **rejected** ("must specify requests.cpu"), unless a LimitRange in the namespace supplies defaults.
</details>

<details><summary>17. A Deployment exists but has 0 pods after a quota was added. Where's the error?</summary>

Not on the pods, because none exist. Look at the ReplicaSet's events: `k describe rs -n ns` shows `FailedCreate … exceeded quota`.
</details>

<details><summary>18. Init container semantics?</summary>

Init containers run **sequentially**, each **to completion**, before the app containers start. If one fails, the pod restarts it according to `restartPolicy`. Pod status shows `Init:0/2`, `Init:Error` or `Init:CrashLoopBackOff`. Logs: `k logs po -c <init-name>`.
</details>

<details><summary>19. How do you declare a native sidecar?</summary>

Put it in `initContainers` with `restartPolicy: Always`. It starts before the app containers, keeps running alongside them, and is stopped after them, which matters for Jobs.
</details>

<details><summary>20. How do containers in a pod share data and network?</summary>

They share the network namespace, so they reach each other on `localhost:<port>` and can't both bind the same port. For files, mount an `emptyDir` volume into each container.
</details>

<details><summary>21. Expose the pod's name and node to the app without hard-coding?</summary>

Use the downward API: `env[].valueFrom.fieldRef.fieldPath: metadata.name`, `spec.nodeName`, `status.podIP`. For resources: `resourceFieldRef.resource: limits.memory`.
</details>

<details><summary>22. Set env or resources on an existing Deployment without editing YAML?</summary>

```bash
k set env deploy/web --from=configmap/app
k set env deploy/web LOG=debug
k set resources deploy/web -c nginx --requests=cpu=100m,memory=128Mi --limits=cpu=200m,memory=256Mi
```
</details>

<details><summary>23. Container status shows `OOMKilled` and restarts keep climbing. What are the two fixes?</summary>

Raise `limits.memory`, or fix the app's memory use. Confirm first with `k describe po` (`Last State: Terminated, Reason: OOMKilled, Exit Code: 137`).
</details>

## Speed pointers

```bash
k create cm app --from-literal=MODE=prod $do
k create secret generic db --from-literal=PASS=x $do
k run web --image=nginx $do > web.yaml          # then add probes/resources/volumes by hand
k set resources deploy/web --requests=cpu=100m,memory=64Mi
k create quota q1 --hard=pods=5,requests.cpu=1,limits.memory=2Gi -n ns
k explain pod.spec.containers.livenessProbe
```

Pod with everything in this topic, to keep as a reference skeleton:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: full
spec:
  initContainers:
  - name: wait-db
    image: busybox:1.36
    command: ["sh", "-c", "until nslookup db; do sleep 2; done"]
  - name: log-shipper              # native sidecar
    image: busybox:1.36
    restartPolicy: Always
    command: ["sh", "-c", "tail -F /logs/app.log"]
    volumeMounts: [{name: logs, mountPath: /logs}]
  containers:
  - name: app
    image: nginx:1.27
    envFrom:
    - configMapRef: {name: app}
    env:
    - name: DB_PASS
      valueFrom:
        secretKeyRef: {name: db, key: PASS}
    - name: POD_NAME
      valueFrom:
        fieldRef: {fieldPath: metadata.name}
    resources:
      requests: {cpu: 100m, memory: 128Mi}
      limits: {cpu: 200m, memory: 256Mi}
    startupProbe:
      httpGet: {path: /, port: 80}
      failureThreshold: 30
      periodSeconds: 5
    livenessProbe:
      httpGet: {path: /, port: 80}
      periodSeconds: 10
    readinessProbe:
      tcpSocket: {port: 80}
    volumeMounts:
    - {name: cfg, mountPath: /etc/app, readOnly: true}
    - {name: logs, mountPath: /logs}
  volumes:
  - name: cfg
    configMap: {name: app}
  - name: logs
    emptyDir: {}
```

**Docs:** Tasks → Configure Pods and Containers → *Configure a Pod to Use a ConfigMap*, *Configure Liveness, Readiness and Startup Probes*, *Assign Memory/CPU Resources*. Concepts → Workloads → Pods → *Sidecar Containers* / *Init Containers*. Policy → *Limit Ranges* / *Resource Quotas*.

## Lab: build (~60 min)

1. **ConfigMap propagation.** Create cm `app` with `MODE=v1`. Run a deployment that consumes it both via `envFrom` and as a volume at `/etc/app`. Change it to `MODE=v2`, then within 90s compare `k exec … -- env | grep MODE` with `cat /etc/app/MODE`. Run `k rollout restart` and compare again.
2. **Secrets.** Create `db` imperatively, decode it, and mount it as a file with `defaultMode: 0400`. Check the permissions with `ls -l` inside the pod.
3. **Probes.** Deploy nginx with a readiness probe on `/ready` (which doesn't exist). Watch `READY 0/1` and run `k get endpointslices -l kubernetes.io/service-name=<svc>` to see no ready endpoints. Fix it to `/` and watch the endpoint appear.
4. **QoS.** Create three pods for Guaranteed, Burstable and BestEffort, and check `.status.qosClass` on each.
5. **OOM.** Generate `k run oom --image=polinux/stress $do --command -- stress --vm 1 --vm-bytes 200M`, add `resources.limits.memory: 64Mi` (`k run` no longer has a `--limits` flag), apply it, and watch for `OOMKilled`.
6. **Quota and LimitRange.** In ns `capped`, add a quota with `requests.cpu=500m,pods=3`. Create a deploy with 5 replicas and no requests, and find the error. Add a LimitRange with a default request of `100m` and see how many pods start.
7. **Init and sidecar.** Apply the `full` skeleton above. Watch `Init:0/2` until you create a Service `db` (any selector), then confirm both containers are running.

## Lab: break/fix (~45 min)

| # | Inject | Symptom | Fix |
|---|---|---|---|
| B1 | Pod with `configMapKeyRef` to a missing key | `CreateContainerConfigError` | add the key, or set `optional: true` |
| B2 | Pod mounting secret `nope` | stuck in `ContainerCreating`; Events: `MountVolume.SetUp failed … secret "nope" not found` | create the secret |
| B3 | Liveness `httpGet` on port 8080 for nginx (which listens on 80) | restart count climbs, Events: `Liveness probe failed: connection refused` | fix the port |
| B4 | `memory: 128m` typo in limits | pod fails to start, or is OOMKilled instantly | use `128Mi` |
| B5 | Quota `pods=2`, scale deploy to 4 | 2 pods only, no pod errors | `k describe rs` → raise the quota or scale down |
| B6 | Init container `command: ["false"]` | `Init:CrashLoopBackOff` | `k logs po -c <init>`, then fix |
| B7 | Image pulled from a private registry without `imagePullSecrets` | `ErrImagePull`, `401`/`unauthorized` in Events | create a `docker-registry` secret and reference it |

## Edge cases that cost points
- `subPath` mounts **never** pick up cm or secret updates.
- `envFrom` silently skips keys that aren't valid env var names (e.g. `app.conf`). Check `k describe po` for a warning event.
- Copying `data:` from docs and pasting a plain-text value (not base64) makes the apiserver reject the secret or decode it to garbage. Use `stringData` for plain text.
- A readiness probe never restarts anything. If the task says "restart when unhealthy", that's **liveness**.
- `k set resources` with no `-c` changes every container in the template.
- A quota on `limits.*` also forces every new pod to declare limits.

## Quiz

Pass mark 80% (11/14). ⏱ items: target 5 min each. Run the items in order; they build on each other in ns `quiz2`.

1. You update a cm consumed via `envFrom`. Does the running pod see it?
2. Which QoS class does a pod with only `limits: {cpu: 1, memory: 1Gi}` get, and why?
3. What exit code and reason do you see for a container that exceeded its memory limit?
4. Readiness probe failing: restart, endpoint removal, or both?
5. Where do you look when a Deployment shows `0/3` but `k get po` lists no pods?
6. How do you declare a native sidecar container?
7. What does `immutable: true` buy you besides safety?
8. ⏱ In ns `quiz2`, create cm `web-cfg` with `index.html` = `hello` and mount it so nginx serves it at `/`. Verify with a curl from a temp pod.
9. ⏱ Create secret `api-key` with `KEY=abc123` and expose it to deployment `api` (image `nginx`) as env var `API_KEY`. Verify with `k exec`.
10. ⏱ Add a liveness probe to deploy `api`: HTTP GET `/` on port 80, every 5s, failing after 2 attempts.
11. ⏱ Make every container in deploy `api` request `50m` CPU and `64Mi` memory, with limits of `100m` and `128Mi`. What QoS class results?
12. ⏱ Setup: `k create secret generic db --from-literal=PASS=hunter2 -n quiz2`. Write the decoded value of key `PASS` to `/tmp/pass.txt`.
13. ⏱ Create pod `two` with an `nginx` container and a `busybox` container that runs `wget -qO- localhost` every 5s. Show the busybox logs proving it reaches nginx.
14. ⏱ (Run last: this changes the namespace.) Cap `quiz2` at 4 pods and `1Gi` total memory requests, then show the quota usage. What now happens to a new pod with no memory request? Clean up afterwards with `k delete ns quiz2`.

<details><summary>Answers</summary>

1. No. Env vars are fixed when the container starts. Run `k rollout restart deploy/<name>`.
2. **Guaranteed**. Requests default to the limits, so they're equal.
3. Exit code **137**, reason **OOMKilled**.
4. Endpoint removal only.
5. `k describe rs -n <ns>` (and `k get events`). The ReplicaSet's `FailedCreate` events show quota, admission or SA errors.
6. In `initContainers` with `restartPolicy: Always`.
7. The kubelet stops watching it, which cuts apiserver load.
8. ```bash
   k create ns quiz2
   k create cm web-cfg --from-literal=index.html=hello -n quiz2
   k create deploy web --image=nginx -n quiz2 $do > web.yaml
   # add to the container: volumeMounts: [{name: html, mountPath: /usr/share/nginx/html}]
   # add to the pod spec: volumes: [{name: html, configMap: {name: web-cfg}}]
   k apply -f web.yaml && k expose deploy web --port=80 -n quiz2
   k run t --rm -it --restart=Never --image=busybox:1.36 -n quiz2 -- wget -qO- web
   ```
9. ```bash
   k create secret generic api-key --from-literal=KEY=abc123 -n quiz2
   k create deploy api --image=nginx -n quiz2
   k set env deploy/api --from=secret/api-key --prefix=API_ -n quiz2    # gives API_KEY
   k exec deploy/api -n quiz2 -- printenv API_KEY
   ```
   (Or add `env: - name: API_KEY, valueFrom.secretKeyRef {name: api-key, key: KEY}` by hand.)
10. `k edit deploy api -n quiz2` and add:
    ```yaml
    livenessProbe:
      httpGet: {path: /, port: 80}
      periodSeconds: 5
      failureThreshold: 2
    ```
11. ```bash
    k set resources deploy/api -n quiz2 --requests=cpu=50m,memory=64Mi --limits=cpu=100m,memory=128Mi
    ```
    **Burstable** (requests ≠ limits).
12. ```bash
    k get secret db -n quiz2 -o jsonpath='{.data.PASS}' | base64 -d > /tmp/pass.txt
    ```
13. ```yaml
    apiVersion: v1
    kind: Pod
    metadata: {name: two, namespace: quiz2}
    spec:
      containers:
      - {name: nginx, image: nginx}
      - name: poller
        image: busybox:1.36
        command: ["sh", "-c", "while true; do wget -qO- localhost; sleep 5; done"]
    ```
    `k logs two -c poller -n quiz2`
14. ```bash
    k create quota q -n quiz2 --hard=pods=4,requests.memory=1Gi
    k describe quota q -n quiz2
    ```
    A new pod without `requests.memory` is **rejected** at admission, unless a LimitRange supplies a default.
</details>

## Done criteria
- [ ] Quiz ≥ 11/14, each ⏱ item in under 5 min
- [ ] Can predict cm propagation and QoS class without testing
- [ ] Wrote the `full` pod skeleton from memory, using only `k explain`
- [ ] All seven break/fix cases solved
- [ ] Score logged in [progress.md](progress.md)
