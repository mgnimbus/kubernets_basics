# K8s-101

Reference:

- https://kubernetes.io/docs/reference/kubectl/quick-reference/
- https://kubernetes.io/docs/reference/kubectl/generated/
- https://kubernetes.io/docs/reference/generated/kubectl/kubectl-commands (deprecated, replaced by the link above)
- https://kubernetes.io/docs/reference/kubectl/conventions/

## Shell setup

To set up completion and the alias in a new env (zsh):

```bash
source <(kubectl completion zsh)
alias k=kubectl
```

For bash:

```bash
source <(kubectl completion bash)
alias k=kubectl
complete -o default -F __start_kubectl k
```

## Reading objects and fields

```bash
kubectl get po -n default -o wide          # adds node and Pod IP
kubectl get po -n default -o yaml          # full object
kubectl get po -n default -o jsonpath='{.items[*].metadata.name}'
kubectl get po -n default --sort-by=.metadata.creationTimestamp
kubectl get po -A --field-selector=status.phase=Running

kubectl explain pod.spec.containers        # field docs from the API server
kubectl explain deploy.spec.strategy --recursive
```

## Pod

- Pods are the smallest deployable units of computing that you can create and manage in Kubernetes.

- The "one-container-per-Pod" model is the most common Kubernetes use case; in this case, you can think of a Pod as a wrapper around a single container; Kubernetes manages Pods rather than managing the containers directly.

- Pod can contain init containers that run during Pod startup. You can also inject ephemeral containers for debugging a running Pod.

- Pods that run multiple containers that need to work together. A Pod can encapsulate an application composed of multiple co-located containers that are tightly coupled and need to share resources. These co-located containers form a single cohesive unit.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx
  labels:
    name: myapp-pod
    type: front-end
spec:
  containers:
  - name: nginx-container
    image: nginx
```

## Init and sidecar containers

- Init containers run one at a time, each to completion, before the app containers start.
- A sidecar is an init container with `restartPolicy: Always`: it starts before the app containers and keeps running for the life of the Pod.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web-with-helpers
spec:
  initContainers:
    - name: init-page
      image: busybox
      command: ["sh", "-c", "echo hello > /work/index.html"]
      volumeMounts:
        - name: html
          mountPath: /work
    - name: log-tailer          # sidecar
      image: busybox
      restartPolicy: Always
      command: ["sh", "-c", "tail -F /logs/access.log"]
      volumeMounts:
        - name: logs
          mountPath: /logs
  containers:
    - name: web
      image: nginx
      volumeMounts:
        - name: html
          mountPath: /usr/share/nginx/html
        - name: logs
          mountPath: /var/log/nginx
  volumes:
    - name: html
      emptyDir: {}
    - name: logs
      emptyDir: {}
```

## Probes and resources

- `startupProbe` holds off the other probes until the app has started.
- `livenessProbe` failure restarts the container.
- `readinessProbe` failure removes the Pod from Service endpoints.
- The scheduler places Pods by `requests`. `limits` are enforced at runtime: CPU is throttled, a container over its memory limit can be OOMKilled.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web-probes
spec:
  containers:
    - name: web
      image: nginx
      ports:
        - containerPort: 80
      resources:
        requests:
          cpu: 100m
          memory: 128Mi
        limits:
          cpu: 500m
          memory: 256Mi
      startupProbe:
        httpGet:
          path: /
          port: 80
        failureThreshold: 30
        periodSeconds: 2
      livenessProbe:
        httpGet:
          path: /
          port: 80
        periodSeconds: 10
      readinessProbe:
        httpGet:
          path: /
          port: 80
        periodSeconds: 5
```

## Run commands inside a Pod

```bash
kubectl exec -n default web-probes -- nginx -v
kubectl exec -n default -it web-probes -- sh
kubectl exec -n default web-with-helpers -c web -- cat /usr/share/nginx/html/index.html
```

## ReplicaSet

- A ReplicaSet ensures that a specified number of pod replicas are running at any given time. However, a Deployment is a higher-level concept that manages ReplicaSets and provides declarative updates to Pods along with a lot of other useful features. Therefore, we recommend using Deployments instead of directly using ReplicaSets, unless you require custom update orchestration or don't require updates at all.

- This actually means that you may never need to manipulate ReplicaSet objects: use a Deployment instead, and define your application in the spec section


```yaml
apiVersion: apps/v1
kind: ReplicaSet
metadata:
  name: myapp-rs
  labels:
      type: front-end
spec:
  template:
    metadata:
      labels:
        type: front-end
    spec:
      containers:
        - name: nginx-container
          image: nginx
  replicas: 3
  selector:
    matchLabels:
      type: front-end              
```

- To increase the number of replicas, edit the manifest and run `kubectl replace`, or use `kubectl scale` as below. `scale` changes only the live object, so the file still says 3.

```bash
kubectl scale -n default --replicas=6 replicaset myapp-rs

kubectl get rs -n default
kubectl replace -n default -f myapp-rs.yaml    # update the rs
kubectl delete rs -n default myapp-rs          # also deletes the underlying pods
```

# Deployments

- A Deployment provides declarative updates for Pods and ReplicaSets.

- You describe a desired state in a Deployment, and the Deployment Controller changes the actual state to the desired state at a controlled rate. You can define Deployments to create new ReplicaSets, or to remove existing Deployments and adopt all their resources with new Deployments.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: httpd-frontend
  labels:
      type: frontend-deploy
spec:
  template:
    metadata:
      labels:
        type: front-end
    spec:
      containers:
        - name: http-container
          image: httpd:2.4-alpine
  replicas: 3
  selector:
    matchLabels:
      type: front-end
```

```bash
kubectl create -n default -f myapp-deploy.yaml
kubectl scale -n default --replicas=6 deployment httpd-frontend

kubectl get deploy -n default
kubectl replace -n default -f myapp-deploy.yaml    # update the deployment
kubectl delete deploy -n default httpd-frontend    # also deletes its ReplicaSets and pods
```

### To Create the above workload with kubectl command


Create an NGINX Pod

```bash
kubectl run nginx --image=nginx -n default
```
Generate Pod manifest YAML (`-o yaml`). Don't create it (`--dry-run`)
```bash
kubectl run nginx --image=nginx --dry-run=client -o yaml -n default
```
Create a deployment
```bash
kubectl create deployment nginx --image=nginx -n default
```
Generate Deployment YAML (`-o yaml`). Don't create it (`--dry-run`)
```bash
kubectl create deployment nginx --image=nginx --dry-run=client -o yaml -n default
```
Generate Deployment YAML file (`-o yaml`). Don't create it (`--dry-run`) and save it to a file.
```bash
kubectl create deployment nginx --image=nginx --dry-run=client -o yaml -n default > nginx-deployment.yaml
```
Make necessary changes to the file (for example, adding more replicas) and then create the deployment.
```bash
kubectl create -f nginx-deployment.yaml -n default
```
In k8s version 1.19+, we can specify the --replicas option to create a deployment with 4 replicas.

```bash
kubectl create deployment nginx --image=nginx --replicas=4 --dry-run=client -o yaml -n default > nginx-deployment.yaml

# busybox exits at once without a command, so give it one
kubectl create deployment deployment-1 --image=busybox --replicas=4 --dry-run=client -o yaml -n default -- sleep 3600 > deployment-definition-1.yaml
```


# DaemonSet

A DaemonSet runs one copy of a Pod on every node (or every matching node): log collectors, node exporters, network agents. It has no `replicas` field, and `kubectl create` has no `daemonset` generator: generate a Deployment manifest, change `kind`, and remove `replicas`, `strategy` and `status`.

```yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: node-logger
spec:
  selector:
    matchLabels:
      app: node-logger
  template:
    metadata:
      labels:
        app: node-logger
    spec:
      containers:
        - name: logger
          image: busybox
          command: ["sh", "-c", "sleep 1d"]
```

```bash
kubectl get ds -n default -o wide
```

# Static Pods

- The kubelet on one node runs them from a manifest directory (`staticPodPath`, `/etc/kubernetes/manifests` on kubeadm). No scheduler or controller is involved. The kubeadm control plane runs this way.
- The API server shows a read-only mirror Pod named `<pod-name>-<node-name>`. Deleting it with kubectl does not stop the container; remove the file on the node.

```bash
# on the control-plane node
sudo grep staticPodPath /var/lib/kubelet/config.yaml
kubectl run audit --image=nginx --dry-run=client -o yaml -n default | sudo tee /etc/kubernetes/manifests/audit.yaml
```

# Service

Expose an application running in your cluster behind a single outward-facing endpoint, even when the workload is split across multiple backends.

In Kubernetes, a Service is a method for exposing a network application that is running as one or more Pods in your cluster. You use a Service to make that set of Pods available on the network so that clients can interact with it.

If you use a Deployment to run your app, that Deployment can create and destroy Pods dynamically. From one moment to the next, you don't know how many of those Pods are working and healthy; you might not even know what those healthy Pods are named. Kubernetes Pods are created and destroyed to match the desired state of your cluster. Pods are ephemeral resources (you should not expect that an individual Pod is reliable and durable).

Each Pod gets its own IP address (Kubernetes expects network plugins to ensure this). For a given Deployment in your cluster, the set of Pods running in one moment in time could be different from the set of Pods running that application a moment later.

This leads to a problem: if some set of Pods (call them "backends") provides functionality to other Pods (call them "frontends") inside your cluster, how do the frontends find out and keep track of which IP address to connect to, so that the frontend can use the backend part of the workload?


## type: NodePort

For a node port Service, Kubernetes additionally allocates a port (TCP, UDP or SCTP to match the protocol of the Service). Every node in the cluster configures itself to listen on that assigned port and to forward traffic to one of the ready endpoints associated with that Service. You'll be able to contact the type: NodePort Service, from outside the cluster, by connecting to any node using the appropriate protocol (for example: TCP), and the appropriate port (as assigned to that Service).

```yaml
apiVersion: v1
kind: Service
metadata:
  name: myapp-service
  labels:
    tier: frnd-svc
spec:
  type: NodePort
  selector:
    type: front-end
  ports:
    # port: the Service port (compulsory)
    - port: 80
      # targetPort: where the application listens in the Pod; defaults to port
      targetPort: 80
      # nodePort: opened on every node (30000-32767); auto-assigned if omitted
      nodePort: 30007
```

The Service sends traffic to Pods whose labels match **all** the `selector` entries.

| Field | Where it listens | Notes |
|---|---|---|
| `port` | Service cluster IP | required |
| `targetPort` | container | defaults to `port` |
| `nodePort` | every node | NodePort and LoadBalancer only |

An empty endpoints list means the selector matches no ready Pod:

```bash
kubectl get svc,endpointslices -n default
kubectl describe svc myapp-service -n default    # shows Selector and Endpoints
```

## type: ClusterIP
Exposes the Service on a cluster-internal IP. Choosing this value makes the Service only reachable from within the cluster. This is the default that is used if you don't explicitly specify a type for a Service. You can expose the Service to the public internet using an Ingress or a Gateway.

Simple clusterIP svc

```yaml
apiVersion: v1
kind: Service
metadata:
  name: myapp-bknd-svc
  labels:
    tier: myapp-bknd-svc
spec:
  type: ClusterIP    # default
  ports:
    - port: 80
      targetPort: 80
  selector:
    name: myapp-db
    type: backend
```

## type: LoadBalancer

- Traffic from the external load balancer is directed at the backend Pods.

- To implement a Service of type: LoadBalancer, Kubernetes typically starts off by making the changes that are equivalent to you **requesting a Service of type: NodePort**. The cloud-controller-manager component then configures the external load balancer to forward traffic to that assigned node port.


Simple LoadBalancer svc
```yaml
apiVersion: v1
kind: Service
metadata:
  name: app-svc
spec:
  type: LoadBalancer
  selector:
    app: myapp
  ports:
    - protocol: TCP
      port: 80
      targetPort: 9376
```

`EXTERNAL-IP` stays `<pending>` when nothing in the cluster provisions load balancers (for example a plain kubeadm lab).

```bash
kubectl expose deployment httpd-frontend --type=LoadBalancer --port=80 --target-port=80 --name=httpd-lb -n default
kubectl get svc httpd-lb -n default
```

# Namespace

In Kubernetes, namespaces provide a mechanism for isolating groups of resources within a single cluster. Names of resources need to be unique within a namespace, but not across namespaces. Namespace-based scoping **is applicable only for namespaced objects (e.g. Deployments, Services, etc.)** and **not for cluster-wide objects (e.g. StorageClass, Nodes, PersistentVolumes, etc.)**.

## Kubernetes starts with four initial namespaces:

- **default**
    - Kubernetes includes this namespace so that you can start using your new cluster without first creating a namespace.
    
- **kube-node-lease**
    - This namespace holds Lease objects associated with each node. Node leases allow the kubelet to send heartbeats so that the control plane can detect node failure.

- **kube-public**
    - This namespace is readable by all clients (including those not authenticated). This namespace is mostly reserved for cluster usage, in case some resources should be visible and readable publicly throughout the whole cluster. The public aspect of this namespace is only a convention, not a requirement.

- **kube-system**
    - The namespace for objects created by the Kubernetes system


### Creating a namespace

```bash
k create ns dev

k get ns

kubectl get namespaces --show-labels

k delete ns test    # this deletes everything in the namespace!

k get po -n kube-system

kubectl get pods -l app=myapp -n dev
```

## Namespaces and DNS
When you create a Service, it creates a corresponding DNS entry of the form **`<service-name>.<namespace-name>.svc.cluster.local`**. If a container uses only `<service-name>`, it resolves to the Service in its own namespace. This is useful for using the same configuration across namespaces such as Development, Staging and Production. To reach across namespaces, use the fully qualified domain name (FQDN).

## Not all objects are in a namespace
Most Kubernetes resources (e.g. pods, services, replication controllers) are in some namespace. However, Namespace objects are not themselves in a namespace, and low-level resources such as nodes and persistentVolumes are not in any namespace.

#### In a namespace
```bash
kubectl api-resources --namespaced=true
```
#### Not in a namespace
```bash
kubectl api-resources --namespaced=false
```
## Automatic labelling 
The Kubernetes control plane sets an immutable label **kubernetes.io/metadata.name on all namespaces**. The value of the label is the namespace name.


To deploy a Pod in a particular namespace:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx
  namespace: dev
  labels:
    app: myapp
    type: frontend
spec:
  containers:
  - name: nginx
    image: nginx
```

To set `dev` as the namespace of the current context:

```bash
k config set-context --current --namespace=dev
```

## Resource Quotas

A resource quota, defined by a ResourceQuota object, provides constraints that limit aggregate resource consumption per namespace. It can limit the quantity of objects that can be created in a namespace by type, as well as the total amount of compute resources that may be consumed by resources in that namespace.

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-resources
  namespace: dev
spec:
  hard:
    pods: "10"
    requests.cpu: "1"
    requests.memory: "1Gi"
    limits.cpu: "2"
    limits.memory: "2Gi"
```

With a quota on CPU or memory, a new Pod that doesn't set those requests and limits is rejected. A LimitRange supplies per-container defaults.

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: container-defaults
  namespace: dev
spec:
  limits:
    - type: Container
      defaultRequest:
        cpu: 100m
        memory: 128Mi
      default:           # default limits
        cpu: 500m
        memory: 256Mi
```

```bash
kubectl describe quota -n dev
kubectl describe limitrange -n dev
```

## Imperative vs Declarative 

### Imperative

### Create Objects

```bash
k run nginx --image=nginx -n dev

k create deploy nginx --image=nginx -n dev

k run redis --image=redis:alpine --labels='tier=db' -n dev
k run redis-test --image=redis:alpine --labels='tier=db,name=test' -n dev

# list all pod labels
k get po --show-labels -n dev

# use a label selector to filter the required pods
kubectl get pods -l env=test -n dev

kubectl create service clusterip redis-service --tcp=6379:6379 -n dev

k create deploy webapp --image=kodekloud/webapp-color --replicas=3 -n dev

k run nginx-port --image=nginx --port=80 -n dev
k run nginx-exposed --image=nginx --port=80 --expose=true --labels='app=http,tier=frontend,env=dev' -n dev
```

Usage synopses (not runnable as written):

```text
kubectl create service clusterip NAME [--tcp=<port>:<targetPort>] [--dry-run=server|client|none]
kubectl run NAME --image=image [--env="key=value"] [--port=port] [--dry-run=server|client] [--overrides=inline-json] [--command] -- [COMMAND] [args...]
```

### Update Objects

```bash
k scale deploy nginx --replicas=5 -n dev

# set the nginx container image of deployment nginx to nginx:1.9.1
k set image deploy nginx nginx=nginx:1.9.1 -n dev

# delete and recreate the objects
k replace --force -f dev.yaml -n dev
```

### Declarative

```bash
k apply -f dev.yaml -n dev
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nicepod
  labels:
    App: dev
spec:
  containers:
    - name: web
      image: nginx
      ports:
        - name: web
          containerPort: 80
          protocol: TCP
```


While you would be working mostly the declarative way - using definition files, imperative commands can help in getting one-time tasks done quickly, as well as generate a definition template easily. This would help save a considerable amount of time during your exams.

Before we begin, familiarize yourself with the two options that can come in handy while working with the below commands:

`--dry-run`: by default the resource is created as soon as the command runs. To only test your command, use `--dry-run=client`. This does not create the resource; it shows what would be sent.

`-o yaml`: outputs the resource definition in YAML format on screen.



Use the above two in combination to generate a resource definition file quickly, that you can then modify and create resources as required, instead of creating the files from scratch.


### POD

Create an NGINX Pod
```bash
kubectl run nginx --image=nginx -n default
```

Generate Pod manifest YAML (`-o yaml`). Don't create it (`--dry-run`)
```bash
kubectl run nginx --image=nginx --dry-run=client -o yaml -n default
```

### Deployment

Create a deployment
```bash
kubectl create deployment nginx --image=nginx -n default
```

Generate Deployment YAML (`-o yaml`). Don't create it (`--dry-run`)
```bash
kubectl create deployment nginx --image=nginx --dry-run=client -o yaml -n default
```

Generate Deployment with 4 Replicas
```bash
kubectl create deployment nginx --image=nginx --replicas=4 -n default
```

You can also scale a deployment using the kubectl scale command.
```bash
kubectl scale deployment nginx --replicas=4 -n default
```
Another way is to save the YAML definition to a file and modify it:
```bash
kubectl create deployment nginx --image=nginx --dry-run=client -o yaml -n default > nginx-deployment.yaml
```

You can then update the YAML file with the replicas or any other field before creating the deployment.


### Service

Create a Service named redis-service of type ClusterIP to expose pod redis on port 6379
```bash
kubectl expose pod redis --port=6379 --name=redis-service --dry-run=client -o yaml -n default
```

(This automatically uses the pod's labels as selectors.)

Or:

```bash
kubectl create service clusterip redis --tcp=6379:6379 --dry-run=client -o yaml -n default
```

(This does not use the pod's labels as selectors; it assumes the selector `app=redis`. You cannot pass selectors as an option, so it does not work well if your pod has a different label set. Generate the file and change the selectors before creating the service.)

Create a Service named nginx-service of type NodePort to expose pod nginx's port 80 on port 30080 on the nodes:

```bash
kubectl expose pod nginx --type=NodePort --port=80 --name=nginx-service --dry-run=client -o yaml -n default
```

(This automatically uses the pod's labels as selectors, but you cannot specify the node port. Generate a definition file and add the node port by hand before creating the service.)

Or:

```bash
kubectl create service nodeport nginx --tcp=80:80 --node-port=30080 --dry-run=client -o yaml -n default
```

(This does not use the pod's labels as selectors.)

Each command has a limitation: `kubectl create service` cannot take a selector, and `kubectl expose` cannot take a node port. Prefer `kubectl expose`. If you need a specific node port, generate a definition file with it and add `nodePort` before creating the service.


# Kubernetes Scheduler

In Kubernetes, scheduling refers to making sure that Pods are matched to Nodes so that the kubelet can run them. A scheduler watches for newly created Pods that have no Node assigned.
For every Pod that the scheduler discovers, the scheduler becomes responsible for finding the best Node for that Pod to run on. The scheduler reaches this placement decision taking into account the scheduling principles described below.

kube-scheduler is the default scheduler for Kubernetes and runs as part of the control plane. kube-scheduler is designed so that, if you want and need to, you can write your own scheduling component and use that instead.

Kube-scheduler selects an optimal node to run newly created or not yet scheduled (unscheduled) pods. Since containers in pods - and pods themselves - can have different requirements, the scheduler filters out any nodes that don't meet a Pod's specific scheduling needs. Alternatively, the API lets you specify a node for a Pod when you create it, but this is unusual and is only done in special cases.

In a cluster, Nodes that meet the scheduling requirements for a Pod are called feasible nodes. If none of the nodes are suitable, the pod remains unscheduled until the scheduler is able to place it.

The scheduler finds feasible Nodes for a Pod and then runs a set of functions to score the feasible Nodes and picks a Node with the highest score among the feasible ones to run the Pod. The scheduler then notifies the API server about this decision in a process called binding.

Factors that need to be taken into account for scheduling decisions include individual and collective resource requirements, hardware / software / policy constraints, affinity and anti-affinity specifications, data locality, inter-workload interference, and so on.

## Node selection in kube-scheduler

kube-scheduler selects a node for the pod in a 2-step operation:

  1. Filtering
  2. Scoring

The filtering step finds the set of Nodes where it's feasible to schedule the Pod. For example, the `NodeResourcesFit` filter checks whether a candidate Node has enough available resources to meet a Pod's specific resource requests. After this step, the node list contains any suitable Nodes; often, there will be more than one. If the list is empty, that Pod isn't (yet) schedulable.

In the scoring step, the scheduler ranks the remaining nodes to choose the most suitable Pod placement. The scheduler assigns a score to each Node that survived filtering, basing this score on the active scoring rules.

Finally, kube-scheduler assigns the Pod to the Node with the highest ranking. If there is more than one node with equal scores, kube-scheduler selects one of these at random.

The filtering and scoring behavior is configured with Scheduling Profiles: plugins implement the scheduling stages, including QueueSort, Filter, Score, Reserve, Permit and Bind, and one kube-scheduler can run several profiles. (The older Scheduling Policies, with Predicates and Priorities, were removed in v1.23.)


## Controlling where a Pod runs

| Method | Effect |
|---|---|
| `spec.nodeName` | skips the scheduler and binds straight to that node |
| `nodeSelector` | the node must carry all the listed labels |
| node affinity | label rules with operators, hard (`required...`) or soft (`preferred...`) |
| taints and tolerations | a tainted node repels Pods that don't tolerate the taint |

A toleration only allows a Pod onto a tainted node; it does not attract it there. Taint effects are `NoSchedule`, `PreferNoSchedule` and `NoExecute` (also evicts running Pods).

```bash
# replace w1 with a node name from the first command
kubectl get nodes --show-labels
kubectl label node w1 disktype=ssd
kubectl taint node w1 dedicated=db:NoSchedule
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: db
spec:
  nodeSelector:
    disktype: ssd
  affinity:
    nodeAffinity:
      preferredDuringSchedulingIgnoredDuringExecution:
        - weight: 1
          preference:
            matchExpressions:
              - key: kubernetes.io/hostname
                operator: In
                values: ["w1"]
  tolerations:
    - key: dedicated
      operator: Equal
      value: db
      effect: NoSchedule
  containers:
    - name: db
      image: redis:alpine
```

Clean up the node afterwards:

```bash
kubectl taint node w1 dedicated=db:NoSchedule-
kubectl label node w1 disktype-
```

# Monitoring in k8s
For Kubernetes, the Metrics API offers a basic set of metrics to support automatic scaling and similar use cases. This API makes information available about resource usage for node and pod, including metrics for CPU and memory. If you deploy the Metrics API into your cluster, clients of the Kubernetes API can then query for this information, and you can use Kubernetes' access control mechanisms to manage permissions to do so.

## Metric Server

It's an in-memory service and doesn't store data on disk, so you can't see historical performance data.

For history, use a monitoring solution such as Prometheus, Datadog or Dynatrace.

Kubernetes runs an agent on each node known as the kubelet, which is responsible for receiving instructions from the Kubernetes API master server and running pods on the nodes. The kubelet also contains a sub component known as the cAdvisor or Container Advisor. cAdvisor is responsible for retrieving performance metrics from pods and exposing them through the kubelet API to make the metrics available for the Metrics Server.

![resource metrics pipeline](image.png)

The architecture components, from right to left in the figure, consist of the following:

- **cAdvisor**: daemon for collecting, aggregating and exposing container metrics, included in the kubelet.
- **kubelet**: node agent for managing container resources. Resource metrics are accessible using the `/metrics/resource` and `/stats` kubelet API endpoints.
- **Node level resource metrics**: API provided by the kubelet for discovering and retrieving per-node summarized stats, available through the `/metrics/resource` endpoint.
- **metrics-server**: cluster add-on that collects and aggregates resource metrics pulled from each kubelet. The API server serves the Metrics API for use by HPA, VPA and `kubectl top`. Metrics Server is a reference implementation of the Metrics API.
- **Metrics API**: Kubernetes API supporting access to CPU and memory used for workload autoscaling. To make this work in your cluster, you need an API extension server that provides the Metrics API.

## Metrics API

The metrics-server implements the Metrics API. This API gives CPU and memory usage for the nodes and pods in your cluster. Its primary role is to feed resource usage metrics to the autoscaler components.

On minikube:

```bash
minikube addons enable metrics-server
```

For other environments, apply the release manifest. It deploys the pods, services and roles that let Metrics Server pull metrics from the nodes:

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

Metrics Server needs kubelet serving certificates signed by the cluster CA. kubeadm's are self-signed by default, so **for a lab only**, turn verification off:

```bash
kubectl patch deploy metrics-server -n kube-system --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
```

Give Metrics Server some time to collect data, then view usage:

```bash
kubectl top node
kubectl top pod -n kube-system --sort-by=memory
kubectl top pod -n kube-system --containers
```


## Application Logs

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: event-simulator-pod
  labels:
    App: dev
spec:
  containers:
    - name: event-simulator
      image: kodekloud/event-simulator
```

```bash
k logs -f event-simulator-pod -n default
```

Once the pod is running, we can view the logs using the kubectl logs command with the pod name.


## If a Pod has multiple containers, specify which container you want to monitor

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: event-simulator-pod
  labels:
    App: dev
spec:
  containers:
    - name: event-simulator
      image: kodekloud/event-simulator
    - name: image-processor
      image: some-image-processor    # placeholder, use a real image
```

```bash
k logs -f event-simulator-pod -c event-simulator -n default
```

If there are multiple containers in a Pod, choose one with `-c` (`--container`).

Without `-c`, kubectl uses the container named in the `kubectl.kubernetes.io/default-container` annotation, or else the first container in the Pod. Name it explicitly so you know whose logs you are reading; here that is `event-simulator`.


## Debugging commands

```bash
k logs event-simulator-pod -c event-simulator --previous -n default    # the crashed instance
k logs event-simulator-pod --all-containers --tail=20 -n default
k describe po event-simulator-pod -n default                           # state, last state, events
k events --for pod/event-simulator-pod -n default
k events --types=Warning -n default
```

# Deployment strategies

1. Recreate

2. Rolling Update

## Rollout and versioning

```bash
# check the rollout status
kubectl rollout status deployment/abc -n default
kubectl rollout status daemonset/node-logger -n default

# list revisions, or show one of them
kubectl rollout history deployment/abc -n default
kubectl rollout history deployment/abc --revision=2 -n default

# roll back to the previous revision, or to a specific one
kubectl rollout undo deployment/abc -n default
kubectl rollout undo deployment/abc --to-revision=2 -n default

# pause, make several changes, then roll them out together
kubectl rollout pause deployment/abc -n default
kubectl rollout resume deployment/abc -n default

# restart a deployment
kubectl rollout restart deployment/abc -n default

# restart deployments with the app=nginx label
kubectl rollout restart deployment --selector=app=nginx -n default
```

There are two types of deployment strategies.

Say for example, you have five replicas of your web application instance deployed. One way to upgrade these to a newer version is to destroy all of these and then create newer versions of application instances, meaning first, destroy the five running instances and then deploy five new instances of the new application version.

The problem with this, as you can imagine, is that during the period after the older versions are down and before any newer version is up, the application is down and inaccessible to users.

This strategy is known as the recreate strategy, and, thankfully, this is not the default deployment strategy.

The second strategy is where we do not destroy all of them at once.

Instead, we take down the older version and bring up a newer version one by one. This way, the application never goes down, and the upgrade is seamless.

Remember, if you do not specify a strategy while creating the deployment, it will assume rolling update. 

In other words, rolling update is the default deployment strategy.


With Recreate, the old ReplicaSet is scaled down to 0 before the new one is scaled up.

With RollingUpdate, the new ReplicaSet scales up while the old one scales down.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: abc
spec:
  replicas: 5
  strategy:
    type: RollingUpdate      # or Recreate (then remove the rollingUpdate block)
    rollingUpdate:
      maxSurge: 1            # extra Pods allowed above replicas (default 25%)
      maxUnavailable: 1      # Pods allowed to be unavailable (default 25%)
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
        - name: nginx
          image: nginx
```


# Configure Applications

Configuring applications involves understanding the following concepts:

  1. Configuring Command and Arguments on applications

  2. Configuring Environment Variables

  3. Configuring Secrets

## Commands and arguments

| Dockerfile | Pod spec | Meaning |
|---|---|---|
| `ENTRYPOINT` | `command` | the executable |
| `CMD` | `args` | default arguments |

Setting `command` ignores both the image's `ENTRYPOINT` and `CMD`. Setting only `args` keeps the `ENTRYPOINT` and replaces `CMD`.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: sleeper
spec:
  containers:
    - name: sleeper
      image: busybox
      command: ["sleep"]
      args: ["3600"]
```

```bash
kubectl run sleeper-args --image=busybox -n default -- sleep 3600              # sets args
kubectl run sleeper-cmd --image=busybox -n default --command -- sleep 3600     # sets command
```

## Environment variables

Kubernetes expands `$(VAR)` in `command` and `args`; `$VAR` is left to the shell.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: env-demo
spec:
  containers:
    - name: app
      image: busybox
      command: ["sh", "-c", "echo $(GREETING) from $MY_POD; sleep 3600"]
      env:
        - name: GREETING
          value: "hello"
        - name: MY_POD
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
```

```bash
kubectl run env-run --image=nginx --env="APP_COLOR=blue" -n default
kubectl set env deployment/abc APP_COLOR=green -n default
kubectl exec env-demo -n default -- printenv GREETING MY_POD
```

Values can also come from a ConfigMap or a Secret (below).


# ConfigMaps

A ConfigMap is an API object used to store non-confidential data in key-value pairs. Pods can consume ConfigMaps as environment variables, command-line arguments, or as configuration files in a volume.

A ConfigMap allows you to decouple environment-specific configuration from your container images, so that your applications are easily portable.

You can create them imperatively with `kubectl create configmap`, or declaratively with a manifest and `kubectl apply -f`.

```bash
kubectl create configmap my-config --from-literal=key1=config1 --from-literal=key2=config2 -n default
```
If you have many data points to store, refer to a file directly:
```bash
kubectl create configmap my-config-file --from-file=app_config.txt -n default
```

## ConfigMaps and Pods
You can write a Pod spec that refers to a ConfigMap and configures the container(s) in that Pod based on the data in the ConfigMap. The Pod and the ConfigMap must be in the same namespace.

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: game-demo
data:
  # property-like keys; each key maps to a simple value
  player_initial_lives: "3"
  ui_properties_file_name: "user-interface.properties"

  # file-like keys
  game.properties: |
    enemy.types=aliens,monsters
    player.maximum-lives=5    
  user-interface.properties: |
    color.good=purple
    color.bad=yellow
```
There are four different ways that you can use a ConfigMap to configure a container inside a Pod:

  1. Inside a container command and args
  1. Environment variables for a container
  1. Add a file in read-only volume, for the application to read
  1. Write code to run inside the Pod that uses the Kubernetes API to read a ConfigMap

This is an example of a Pod that mounts a ConfigMap in a volume:

These different methods lend themselves to different ways of modeling the data being consumed. For the first three methods, the kubelet uses the data from the ConfigMap when it launches container(s) for a Pod.

The fourth method means you have to write code to read the ConfigMap and its data. However, because you're using the Kubernetes API directly, your application can subscribe to get updates whenever the ConfigMap changes, and react when that happens. By accessing the Kubernetes API directly, this technique also lets you access a ConfigMap in a different namespace.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: configmap-demo-pod
spec:
  containers:
    - name: demo
      image: alpine
      command: ["sleep", "3600"]
      env:
        # Define the environment variable
        - name: PLAYER_INITIAL_LIVES # Notice that the case is different here
                                     # from the key name in the ConfigMap.
          valueFrom:
            configMapKeyRef:
              name: game-demo           # The ConfigMap this value comes from.
              key: player_initial_lives # The key to fetch.
        - name: UI_PROPERTIES_FILE_NAME
          valueFrom:
            configMapKeyRef:
              name: game-demo
              key: ui_properties_file_name
      volumeMounts:
      - name: config
        mountPath: "/config"
        readOnly: true
  volumes:
  # You set volumes at the Pod level, then mount them into containers inside that Pod
  - name: config
    configMap:
      # Provide the name of the ConfigMap you want to mount.
      name: game-demo
      # An array of keys from the ConfigMap to create as files
      items:
      - key: "game.properties"
        path: "game.properties"
      - key: "user-interface.properties"
        path: "user-interface.properties"
```
A ConfigMap doesn't differentiate between single line property values and multi-line file-like values. What matters is how Pods and other objects consume those values.

For this example, defining a volume and mounting it inside the demo container as /config creates two files, /config/game.properties and /config/user-interface.properties, even though there are four keys in the ConfigMap. This is because the Pod definition specifies an items array in the volumes section. If you omit the items array entirely, every key in the ConfigMap becomes a file with the same name as the key, and you get 4 files.

## Using ConfigMaps

ConfigMaps can be mounted as data volumes. ConfigMaps can also be used by other parts of the system, without being directly exposed to the Pod. For example, ConfigMaps can hold data that other parts of the system should use for configuration.

The most common way to use ConfigMaps is to configure settings for containers running in a Pod in the same namespace. You can also use a ConfigMap separately.

For example, you might encounter addons or operators that adjust their behavior based on a ConfigMap.

### Using ConfigMaps as files from a Pod

To consume a ConfigMap in a volume in a Pod:

  1. Create a ConfigMap or use an existing one. Multiple Pods can reference the same ConfigMap.
  1. Modify your Pod definition to add a volume under .spec.volumes[]. Name the volume anything, and have a .spec.volumes[].configMap.name field set to reference your ConfigMap object.
  1. Add a .spec.containers[].volumeMounts[] to each container that needs the ConfigMap. Specify .spec.containers[].volumeMounts[].readOnly = true and .spec.containers[].volumeMounts[].mountPath to an unused directory name where you would like the ConfigMap to appear.
  1. Modify your image or command line so that the program looks for files in that directory. Each key in the ConfigMap data map becomes the filename under mountPath.

Here's an example Pod that mounts the `myconfigmap` ConfigMap:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: mypod
spec:
  containers:
  - name: mypod
    image: redis
    volumeMounts:
    - name: foo
      mountPath: "/etc/foo"
      readOnly: true
  volumes:
  - name: foo
    configMap:
      name: myconfigmap
```
Each ConfigMap you want to use needs to be referred to in .spec.volumes.

If there are multiple containers in the Pod, then each container needs its own volumeMounts block, but only one .spec.volumes is needed per ConfigMap.

### Mounted ConfigMaps are updated automatically

When a ConfigMap currently consumed in a volume is updated, projected keys are eventually updated as well. The kubelet checks whether the mounted ConfigMap is fresh on every periodic sync. However, the kubelet uses its local cache for getting the current value of the ConfigMap. The type of the cache is configurable using the configMapAndSecretChangeDetectionStrategy field in the KubeletConfiguration struct. A ConfigMap can be either propagated by watch (default), ttl-based, or by redirecting all requests directly to the API server. As a result, the total delay from the moment when the ConfigMap is updated to the moment when new keys are projected to the Pod can be as long as the kubelet sync period + cache propagation delay, where the cache propagation delay depends on the chosen cache type (it equals to watch propagation delay, ttl of cache, or zero correspondingly).


## ConfigMaps consumed as environment variables are not updated automatically and require a pod restart.


### Using Configmaps as environment variables

To use a Configmap in an environment variable in a Pod:

  1. For each container in your Pod specification, add an environment variable for each Configmap key that you want to use to the env[].valueFrom.configMapKeyRef field.
  2. **Modify your image and/or command line so that the program looks for values in the specified environment variables**.


This is an example of defining a ConfigMap as a pod environment variable:

The following ConfigMap (myconfigmap.yaml) stores two properties: username and access_level:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: myconfigmap
data:
  username: k8s-admin
  access_level: "1"
```
The following command will create the ConfigMap object:

```bash
kubectl apply -f myconfigmap.yaml -n default
```

The following Pod consumes the content of the ConfigMap as environment variables:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: env-configmap
spec:
  restartPolicy: Never    # printenv exits; don't restart it
  containers:
    - name: app
      command: ["/bin/sh", "-c", "printenv"]
      image: busybox:latest
      envFrom:
        - configMapRef:
            name: myconfigmap
```
The envFrom field instructs Kubernetes to create environment variables from the sources nested within it. The inner configMapRef refers to a ConfigMap by its name and selects all its key-value pairs. Add the Pod to your cluster, then retrieve its logs to see the output from the printenv command. This should confirm that the two key-value pairs from the ConfigMap have been set as environment variables:


```bash
kubectl apply -f env-configmap.yaml -n default
kubectl logs env-configmap -n default
```

Sometimes a Pod won't require access to all the values in a ConfigMap. For example, you could have another Pod which only uses the username value from the ConfigMap. For this use case, you can use the env.valueFrom syntax instead, which lets you select individual keys in a ConfigMap. The name of the environment variable can also be different from the key within the ConfigMap. For example:


```yaml
apiVersion: v1
kind: Pod
metadata:
  name: env-configmap-key
spec:
  containers:
  - name: envars-test-container
    image: nginx
    env:
    - name: CONFIGMAP_USERNAME
      valueFrom:
        configMapKeyRef:
          name: myconfigmap
          key: username
```
In the Pod created from this manifest, the environment variable `CONFIGMAP_USERNAME` is set to the value of `username` from the ConfigMap. Other keys from the ConfigMap data are not copied into the environment.


## Immutable ConfigMaps

The Kubernetes feature Immutable Secrets and ConfigMaps provides an option to set individual Secrets and ConfigMaps as immutable. For clusters that extensively use ConfigMaps (at least tens of thousands of unique ConfigMap to Pod mounts), preventing changes to their data has the following advantages:

  - protects you from accidental (or unwanted) updates that could cause application outages
  - improves performance of your cluster by significantly reducing load on kube-apiserver, by closing watches for ConfigMaps marked as immutable.

You can create an immutable ConfigMap by setting the immutable field to true. For example:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-settings
data:
  log_level: "info"
immutable: true
```

Once a ConfigMap is marked as immutable, it is not possible to revert this change nor to mutate the contents of the data or the binaryData field. You can only delete and recreate the ConfigMap. Because existing Pods maintain a mount point to the deleted ConfigMap, it is recommended to recreate these pods.

# Secrets

A Secret holds small amounts of sensitive data. It is used much like a ConfigMap, but note:

- `data` values are base64 **encoded, not encrypted**. Anyone who can read the Secret, or create a Pod in its namespace, can read the value.
- etcd stores Secrets unencrypted unless encryption at rest is configured. Restrict access with RBAC.
- `stringData` accepts plain text and is converted to `data` on write. Don't commit real values to git.

```bash
kubectl create secret generic db-secret -n default \
  --from-literal=DB_USER=admin --from-literal=DB_PASSWORD='changeme'
kubectl create secret docker-registry regcred -n default \
  --docker-server=registry.example.com --docker-username=me --docker-password='changeme'
kubectl create secret tls web-tls -n default --cert=tls.crt --key=tls.key

kubectl get secret db-secret -n default -o jsonpath='{.data.DB_PASSWORD}' | base64 -d
```

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: app-secret
type: Opaque
stringData:
  API_KEY: "replace-me"
```

Consume Secrets as environment variables or as files:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secret-demo
spec:
  containers:
    - name: app
      image: nginx
      env:
        - name: DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: db-secret
              key: DB_PASSWORD
      envFrom:
        - secretRef:
            name: app-secret
      volumeMounts:
        - name: creds
          mountPath: /etc/creds
          readOnly: true
  volumes:
    - name: creds
      secret:
        secretName: db-secret
```

As with ConfigMaps, mounted Secrets are updated eventually, while environment variables need a Pod restart. For a private registry, set `spec.imagePullSecrets: [{name: regcred}]`.
