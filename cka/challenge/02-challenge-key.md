# Challenge key · 02: App config

> Open only after the time is up. Grade strictly: an item scores only if its verify output matches.

**Lab-verified:** not yet (offline checks only, 2026-12-22). If a verify command can't pass although your solution is right, don't count the item; note it for a writing session.

## 1. Stacked faults (4 pt)

| Fault | Evidence that reveals it | Fix |
|---|---|---|
| volume uses Secret `api-creds` | `ContainerCreating`, `FailedMount … secret "api-creds" not found` | `secretName: api-cred` |
| key `log_level` | after that: `CreateContainerConfigError`, `couldn't find key log_level` | `key: LOG_LEVEL` |
| liveness on port 8080 | after that: `Running`, then `RESTARTS` climbs, `connection refused` | `port: 80` |

`k edit deploy api -n gate2` fixes all three at once if you read the whole template. Common miss: the third one, because the pods look fine for the first 20–30 seconds. All 4 points or none.

## 2. Quota without defaults (3 pt)

`k describe rs -n gate2-q` → `failed quota: team: must specify limits.memory … requests.memory`. A LimitRange supplies them:

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: mem
  namespace: gate2-q
spec:
  limits:
    - type: Container
      defaultRequest:
        memory: 64Mi
      default:
        memory: 128Mi
```
```bash
k apply -f lr.yaml
k rollout restart deploy/batch -n gate2-q     # don't wait: the ReplicaSet retries with a growing delay
```
Why it fits: 5 pods during the rollout × 64Mi and × 128Mi stay under 512Mi and 1Gi.

## 3. Secret as env and as one file (2 pt)

```bash
k create secret generic pg --from-literal=PASS='s3cret!42' --from-file=ca.crt=$HOME/gate2/ca.crt -n gate2     # single quotes: ! is special in bash
```
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: pg-client
  namespace: gate2
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sleep", "3600"]
      env:
        - name: PGPASSWORD
          valueFrom:
            secretKeyRef:
              name: pg
              key: PASS
      volumeMounts:
        - name: ca
          mountPath: /etc/pg
          readOnly: true
  volumes:
    - name: ca
      secret:
        secretName: pg
        defaultMode: 0400
        items:
          - key: ca.crt
            path: ca.crt
```
Common miss: no `items`, so the password is mounted as a file too.

## 4. Init container, sidecar, main container (3 pt)

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: intake
  namespace: gate2
spec:
  initContainers:
    - name: prep
      image: busybox:1.36
      command: ["sh", "-c", "echo ready > /data/state"]
      volumeMounts:
        - name: data
          mountPath: /data
    - name: tailer
      image: busybox:1.36
      restartPolicy: Always
      command: ["sh", "-c", "tail -F /data/app.log"]
      volumeMounts:
        - name: data
          mountPath: /data
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "while true; do cat /data/state >> /data/app.log; sleep 5; done"]
      volumeMounts:
        - name: data
          mountPath: /data
  volumes:
    - name: data
      emptyDir: {}
```
Common miss: `tailer` under `containers`, which runs but doesn't start before `app`.

## 5. A ConfigMap behind `subPath` (2 pt)

```bash
k patch cm banner -n gate2 --type=merge -p '{"data":{"index.html":"v2"}}'     # leaves footer.html alone
k rollout restart deploy/site -n gate2               # subPath mounts never update
k rollout status deploy/site -n gate2
```
Common miss: waiting for the files to change.

## 6. Guaranteed QoS (2 pt)

```bash
k set resources deploy/calc -n gate2 --requests=cpu=100m,memory=64Mi --limits=cpu=100m,memory=64Mi     # no -c: both containers
```
Common miss: changing only the first container, which leaves the pod `Burstable`.

## 7. Undo a stuck rollout (2 pt)

```bash
k get deploy old-web -n gate2 -o jsonpath='{.spec.template.spec.containers[0].image}' > ~/gate2/bad-image.txt    # nginx:1.29-rc
k rollout undo deploy/old-web -n gate2
```
Common miss: undoing first, and then having to dig the image out of the old ReplicaSet.

## 8. Custom columns (2 pt)

```bash
k get po -n gate2 -o custom-columns='POD:.metadata.name,MEM:.spec.containers[*].resources.limits.memory' > ~/gate2/limits.txt
```
`<none>` for pods without a limit is correct.
