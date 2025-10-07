# Phase 1: Server Setup - GPU Server with Multi-User Access

## Goal
Set up the GPU server with:
- Dynamic resource sharing (CPU, RAM, Storage)
- GPU shared on-demand (who needs it gets it)
- Separate OS environments per colleague
- Remote access from different countries
- **Zero cost** for access layer

---

## Cost Breakdown

### Cloudflare Tunnel: **FREE** ✅
- Unlimited tunnels
- Unlimited bandwidth
- Built-in authentication
- DDoS protection included
- No limitations for your use case

### Dynamic Resource Sharing: **FREE** ✅
- Docker: Free
- Kubernetes (K3s): Free
- NVIDIA Container Toolkit: Free
- All orchestration software: Open source

### Total Cost: **€0/month** for software
Only cost: Electricity for running the server (~€50-150/month depending on GPU usage)

---

## Recommended Architecture

### Why Kubernetes + Separate Namespaces?

Given your requirements:
- ✅ Different OS environments per colleague
- ✅ GPU shared between users (not locked)
- ✅ Storage isolated per user
- ✅ RAM/CPU dynamically allocated
- ✅ Remote access from different countries

**Solution: Kubernetes with namespace per colleague**

```
GPU Server (Physical Machine)
├── Kubernetes Cluster
│   ├── Namespace: colleague-a (User A's environment)
│   │   ├── Pods: Ubuntu 22.04 container
│   │   ├── Storage: 1TB persistent volume
│   │   ├── GPU: Request when needed
│   │   └── Limits: 32GB RAM, 16 CPU cores
│   │
│   ├── Namespace: colleague-b (User B's environment)
│   │   ├── Pods: Ubuntu 20.04 + CUDA 11.8
│   │   ├── Storage: 2TB persistent volume
│   │   ├── GPU: Request when needed
│   │   └── Limits: 48GB RAM, 24 CPU cores
│   │
│   └── Namespace: colleague-c (User C's environment)
│       ├── Pods: Custom Python 3.11 environment
│       ├── Storage: 500GB persistent volume
│       ├── GPU: Request when needed
│       └── Limits: 16GB RAM, 8 CPU cores
```

**GPU Sharing:**
- When colleague A runs GPU job → GPU allocated to namespace-a
- When job finishes → GPU released
- Colleague B can now request GPU → GPU allocated to namespace-b
- Multiple jobs queue automatically if GPU busy

---

## Implementation Plan

### Step 1: Base Server Setup (30 minutes)

**Prerequisites:**
- Ubuntu Server 22.04 LTS installed on GPU machine
- NVIDIA drivers installed
- Internet connection (1Gbps)

**1.1 Update System**
```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl wget git vim htop
```

**1.2 Install NVIDIA Drivers (if not done)**
```bash
# Check if drivers installed
nvidia-smi

# If not installed:
sudo apt install -y nvidia-driver-535
sudo reboot

# After reboot, verify:
nvidia-smi
```

**1.3 Install Docker**
```bash
# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# Add your user to docker group
sudo usermod -aG docker $USER

# Install NVIDIA Container Toolkit
distribution=$(. /etc/os-release;echo $ID$VERSION_ID)
curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey | sudo gpg --dearmor -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
curl -s -L https://nvidia.github.io/libnvidia-container/$distribution/libnvidia-container.list | \
  sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' | \
  sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list

sudo apt-get update
sudo apt-get install -y nvidia-container-toolkit
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker

# Test GPU in Docker
docker run --rm --gpus all nvidia/cuda:12.0-base-ubuntu22.04 nvidia-smi
```

---

### Step 2: Install Kubernetes (K3s) (15 minutes)

**Why K3s?**
- Lightweight (perfect for single server)
- Built-in load balancer
- Easy GPU management
- Production-ready

**2.1 Install K3s**
```bash
# Install K3s (single-node cluster)
curl -sfL https://get.k3s.io | sh -s - --docker

# Wait for it to be ready
sudo k3s kubectl get node

# Set up kubeconfig for your user
mkdir ~/.kube
sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
sudo chown $USER:$USER ~/.kube/config
export KUBECONFIG=~/.kube/config

# Test
kubectl get nodes
```

**2.2 Install NVIDIA GPU Operator**
```bash
# Add NVIDIA Helm repo
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
helm repo add nvidia https://helm.ngc.nvidia.com/nvidia
helm repo update

# Install GPU Operator
kubectl create namespace gpu-operator
helm install gpu-operator nvidia/gpu-operator \
  --namespace gpu-operator \
  --set driver.enabled=false \
  --wait

# Verify GPU available
kubectl get nodes -o json | jq '.items[].status.capacity'
# Should show: "nvidia.com/gpu": "1"
```

---

### Step 3: Set Up Cloudflare Tunnel (20 minutes)

**3.1 Create Cloudflare Account (if needed)**
- Go to https://dash.cloudflare.com/sign-up
- Free plan is sufficient

**3.2 Install cloudflared**
```bash
# Download cloudflared
wget https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb
sudo dpkg -i cloudflared-linux-amd64.deb

# Authenticate
cloudflared tunnel login
# Opens browser - log in to Cloudflare and select domain
```

**3.3 Create Tunnel**
```bash
# Create tunnel
cloudflared tunnel create gpu-server
# Note the Tunnel ID shown

# Create config file
mkdir -p ~/.cloudflared
cat > ~/.cloudflared/config.yml <<EOF
tunnel: gpu-server
credentials-file: /home/$USER/.cloudflared/<TUNNEL_ID>.json

ingress:
  # Kubernetes Dashboard
  - hostname: k8s.yourdomain.com
    service: https://localhost:6443

  # SSH access
  - hostname: ssh.yourdomain.com
    service: ssh://localhost:22

  # JupyterHub (if installed later)
  - hostname: jupyter.yourdomain.com
    service: http://localhost:8000

  # Catch-all rule
  - service: http_status:404
EOF

# Route DNS
cloudflared tunnel route dns gpu-server k8s.yourdomain.com
cloudflared tunnel route dns gpu-server ssh.yourdomain.com
cloudflared tunnel route dns gpu-server jupyter.yourdomain.com
```

**3.4 Run Tunnel as Service**
```bash
# Install as system service
sudo cloudflared service install

# Start service
sudo systemctl start cloudflared
sudo systemctl enable cloudflared

# Check status
sudo systemctl status cloudflared
```

**3.5 Configure Access Policies (Optional but Recommended)**
```bash
# Go to Cloudflare Dashboard → Zero Trust → Access → Applications
# Add application for each subdomain with email authentication
```

---

### Step 4: Create User Namespaces (10 minutes per colleague)

**4.1 Create Namespace for Colleague A**

Create file: `colleague-a-namespace.yaml`
```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: colleague-a
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: colleague-a-quota
  namespace: colleague-a
spec:
  hard:
    requests.cpu: "16"
    requests.memory: 32Gi
    requests.nvidia.com/gpu: "1"
    persistentvolumeclaims: "5"
    requests.storage: "1Ti"
  scopeSelector:
    matchExpressions:
    - operator: In
      scopeName: PriorityClass
      values: ["high", "medium", "low"]
---
apiVersion: v1
kind: LimitRange
metadata:
  name: colleague-a-limits
  namespace: colleague-a
spec:
  limits:
  - max:
      cpu: "16"
      memory: 32Gi
      nvidia.com/gpu: "1"
    min:
      cpu: "100m"
      memory: 100Mi
    type: Container
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: colleague-a-storage
  namespace: colleague-a
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Ti
  storageClassName: local-path
```

Apply:
```bash
kubectl apply -f colleague-a-namespace.yaml
```

**4.2 Create Colleague A's Development Pod**

Create file: `colleague-a-pod.yaml`
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: colleague-a-workspace
  namespace: colleague-a
spec:
  containers:
  - name: workspace
    image: nvidia/cuda:12.0-devel-ubuntu22.04
    command: ["/bin/bash", "-c", "sleep infinity"]
    resources:
      limits:
        nvidia.com/gpu: 1  # Request GPU when needed
        memory: 32Gi
        cpu: "16"
      requests:
        memory: 4Gi  # Minimum guaranteed
        cpu: "2"
    volumeMounts:
    - name: workspace-storage
      mountPath: /workspace
    - name: shared-models
      mountPath: /models
      readOnly: true
  volumes:
  - name: workspace-storage
    persistentVolumeClaim:
      claimName: colleague-a-storage
  - name: shared-models
    hostPath:
      path: /data/shared-models
      type: DirectoryOrCreate
  restartPolicy: Always
```

Apply:
```bash
kubectl apply -f colleague-a-pod.yaml

# Verify pod running
kubectl get pods -n colleague-a

# Access pod
kubectl exec -it colleague-a-workspace -n colleague-a -- /bin/bash
```

**4.3 Create Service Account & Kubeconfig for Colleague A**

```bash
# Create service account
kubectl create serviceaccount colleague-a -n colleague-a

# Create role binding (full access to their namespace)
kubectl create rolebinding colleague-a-admin \
  --clusterrole=admin \
  --serviceaccount=colleague-a:colleague-a \
  --namespace=colleague-a

# Generate kubeconfig for colleague A
./generate-kubeconfig.sh colleague-a colleague-a
```

**generate-kubeconfig.sh** script:
```bash
#!/bin/bash

NAMESPACE=$1
SERVICE_ACCOUNT=$2
SERVER_URL="https://k8s.yourdomain.com"  # Your Cloudflare Tunnel URL

SECRET_NAME=$(kubectl get serviceaccount $SERVICE_ACCOUNT -n $NAMESPACE -o jsonpath='{.secrets[0].name}')
TOKEN=$(kubectl get secret $SECRET_NAME -n $NAMESPACE -o jsonpath='{.data.token}' | base64 -d)
CA_CERT=$(kubectl get secret $SECRET_NAME -n $NAMESPACE -o jsonpath='{.data.ca\.crt}')

cat > ${SERVICE_ACCOUNT}-kubeconfig.yaml <<EOF
apiVersion: v1
kind: Config
clusters:
- cluster:
    certificate-authority-data: ${CA_CERT}
    server: ${SERVER_URL}
  name: gpu-cluster
contexts:
- context:
    cluster: gpu-cluster
    namespace: ${NAMESPACE}
    user: ${SERVICE_ACCOUNT}
  name: ${SERVICE_ACCOUNT}-context
current-context: ${SERVICE_ACCOUNT}-context
users:
- name: ${SERVICE_ACCOUNT}
  user:
    token: ${TOKEN}
EOF

echo "Kubeconfig created: ${SERVICE_ACCOUNT}-kubeconfig.yaml"
```

**4.4 Repeat for Other Colleagues**

Create similar files for colleague-b, colleague-c, etc. with different:
- Storage sizes
- CPU/RAM limits
- Container images (if they want different OS)

---

### Step 5: Install Kubernetes Dashboard (Optional, 15 minutes)

```bash
# Install dashboard
kubectl apply -f https://raw.githubusercontent.com/kubernetes/dashboard/v2.7.0/aio/deploy/recommended.yaml

# Create admin user
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ServiceAccount
metadata:
  name: admin-user
  namespace: kubernetes-dashboard
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: admin-user
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-admin
subjects:
- kind: ServiceAccount
  name: admin-user
  namespace: kubernetes-dashboard
EOF

# Get access token
kubectl -n kubernetes-dashboard create token admin-user

# Expose dashboard via Cloudflare Tunnel
# Add to ~/.cloudflared/config.yml:
#   - hostname: dashboard.yourdomain.com
#     service: https://kubernetes-dashboard.kubernetes-dashboard.svc.cluster.local

# Restart cloudflared
sudo systemctl restart cloudflared

# Access: https://dashboard.yourdomain.com
```

---

### Step 6: Install JupyterHub (Optional, for notebook users)

**If colleagues prefer Jupyter notebooks:**

```bash
# Install JupyterHub with Kubernetes spawner
helm repo add jupyterhub https://hub.jupyter.org/helm-chart/
helm repo update

cat > jupyterhub-config.yaml <<EOF
proxy:
  service:
    type: ClusterIP
singleuser:
  image:
    name: jupyter/tensorflow-notebook
    tag: latest
  cpu:
    limit: 8
    guarantee: 1
  memory:
    limit: 16G
    guarantee: 2G
  extraResource:
    limits:
      nvidia.com/gpu: "1"
    guarantees: {}
  storage:
    capacity: 10Gi
hub:
  config:
    Authenticator:
      admin_users:
        - admin@yourdomain.com
      allowed_users:
        - colleague-a@company.com
        - colleague-b@company.com
EOF

helm install jupyterhub jupyterhub/jupyterhub \
  --namespace jupyterhub \
  --create-namespace \
  --values jupyterhub-config.yaml

# Expose via Cloudflare (already configured in Step 3.3)
```

---

### Step 7: Set Up Monitoring (Optional, 30 minutes)

```bash
# Install kube-prometheus-stack
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

helm install prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace

# Expose Grafana
kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80

# Add to Cloudflare tunnel config:
#   - hostname: monitoring.yourdomain.com
#     service: http://prometheus-grafana.monitoring.svc.cluster.local:80
```

---

## Access Instructions for Colleagues

### For Colleague A (from any country):

**Option 1: Direct Pod Access**
```bash
# Install kubectl locally
# Download kubeconfig from admin (colleague-a-kubeconfig.yaml)
export KUBECONFIG=~/colleague-a-kubeconfig.yaml

# List pods
kubectl get pods

# Access workspace
kubectl exec -it colleague-a-workspace -- /bin/bash

# Now inside the pod - GPU available
nvidia-smi

# Install dependencies
apt update && apt install -y python3-pip
pip3 install torch torchvision --index-url https://download.pytorch.org/whl/cu118

# Run GPU job
python3 my_training_script.py
```

**Option 2: JupyterHub (if installed)**
```
1. Go to: https://jupyter.yourdomain.com
2. Log in with email
3. Start server (select GPU if needed)
4. Work in notebooks
```

**Option 3: VSCode Remote (via kubectl)**
```bash
# Install VSCode + Kubernetes extension
# Connect to cluster using kubeconfig
# Right-click pod → "Attach Visual Studio Code"
# Work directly in the pod
```

---

## GPU Sharing Logic

### How GPU Gets Allocated:

**Scenario 1: Colleague A requests GPU**
```yaml
resources:
  limits:
    nvidia.com/gpu: "1"  # GPU allocated
```
- Pod gets GPU
- GPU locked to this pod
- When job finishes or pod deleted → GPU released

**Scenario 2: Colleague B requests GPU while A is using it**
- Colleague B's pod status: `Pending`
- Reason: `Insufficient nvidia.com/gpu`
- When A's job finishes → B's pod automatically gets GPU

**Scenario 3: Multiple jobs from same colleague**
- Create multiple pods in same namespace
- They queue for GPU automatically
- Can set priority with PriorityClass

**Example: Priority-based GPU scheduling**
```yaml
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: high-priority
value: 1000
globalDefault: false
---
apiVersion: v1
kind: Pod
metadata:
  name: urgent-job
spec:
  priorityClassName: high-priority  # Gets GPU first
  containers:
  - name: training
    image: pytorch/pytorch
    resources:
      limits:
        nvidia.com/gpu: "1"
```

---

## Storage Layout

```
/data/                          # 7TB physical disk
├── shared-models/              # Read-only, shared by all
│   ├── model-v1/
│   ├── model-v2/
│   └── datasets/
├── colleague-a/                # Colleague A's 1TB
│   ├── projects/
│   ├── notebooks/
│   └── outputs/
├── colleague-b/                # Colleague B's 2TB
│   ├── experiments/
│   └── results/
└── colleague-c/                # Colleague C's 500GB
    └── workspace/
```

Mounted in pods:
- `/workspace` → Private storage (1TB for colleague-a)
- `/models` → Shared read-only models

---

## Cost Summary

| Item | Cost |
|------|------|
| Cloudflare Tunnel | **FREE** |
| Kubernetes (K3s) | **FREE** |
| NVIDIA GPU Operator | **FREE** |
| JupyterHub | **FREE** |
| Monitoring (Prometheus/Grafana) | **FREE** |
| **Total Software Cost** | **€0/month** |
| Electricity (estimate) | €50-150/month |

---

## Verification Checklist

After setup, verify:

- [ ] GPU visible in Kubernetes: `kubectl get nodes -o json | jq '.items[].status.capacity'`
- [ ] Cloudflare Tunnel active: `sudo systemctl status cloudflared`
- [ ] Namespace created: `kubectl get namespaces`
- [ ] Storage provisioned: `kubectl get pvc -n colleague-a`
- [ ] Pod running: `kubectl get pods -n colleague-a`
- [ ] GPU accessible in pod: `kubectl exec -n colleague-a colleague-a-workspace -- nvidia-smi`
- [ ] Remote access works: Access from colleague's laptop via kubeconfig
- [ ] Resource limits enforced: Try exceeding quota

---

## Troubleshooting

### GPU not visible in Kubernetes
```bash
# Check GPU operator pods
kubectl get pods -n gpu-operator

# Check logs
kubectl logs -n gpu-operator -l app=nvidia-device-plugin-daemonset

# Restart GPU operator
kubectl delete pods -n gpu-operator -l app=nvidia-device-plugin-daemonset
```

### Cloudflare Tunnel not working
```bash
# Check service
sudo systemctl status cloudflared
sudo journalctl -u cloudflared -f

# Test connectivity
cloudflared tunnel info gpu-server

# Recreate tunnel if needed
cloudflared tunnel delete gpu-server
cloudflared tunnel create gpu-server
```

### Pod stuck in Pending
```bash
# Check why
kubectl describe pod <pod-name> -n <namespace>

# Common issues:
# - GPU already in use (wait or delete other GPU pods)
# - Insufficient resources (adjust limits)
# - Storage not available (check PVC)
```

---

## Next Steps

After Phase 1 complete:
1. ✅ Server accessible from anywhere
2. ✅ GPU shared dynamically
3. ✅ Each colleague has isolated environment
4. ✅ Zero cost for access layer

**Ready for Phase 2**: Build the worker application for AWS integration