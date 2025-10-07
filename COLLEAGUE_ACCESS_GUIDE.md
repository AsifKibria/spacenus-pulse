# Colleague Access Guide

## ✅ asifkibria Account Created!

### Access Information for asifkibria

**Dashboard URL:** https://dashboard.ana.farm

**Login Token (valid 1 year):**
```
eyJhbGciOiJSUzI1NiIsImtpZCI6IlNTc3poOS1HUzVfYlpfSzdHWDhVblVqQWl0YlVlRXBpakxxRjV0VnVxaEEifQ.eyJhdWQiOlsiaHR0cHM6Ly9rdWJlcm5ldGVzLmRlZmF1bHQuc3ZjLmNsdXN0ZXIubG9jYWwiLCJrM3MiXSwiZXhwIjoxNzkxMzkyNDQyLCJpYXQiOjE3NTk4NTY0NDIsImlzcyI6Imh0dHBzOi8va3ViZXJuZXRlcy5kZWZhdWx0LnN2Yy5jbHVzdGVyLmxvY2FsIiwianRpIjoiZTJhN2M2OGMtNmFlMi00ZGExLWJkNTAtYjU0Nzk5NTA2NWM0Iiwia3ViZXJuZXRlcy5pbyI6eyJuYW1lc3BhY2UiOiJhc2lma2licmlhIiwic2VydmljZWFjY291bnQiOnsibmFtZSI6ImFzaWZraWJyaWEiLCJ1aWQiOiI3YWMwOTQ5NC0zMzYwLTQzOGItYjg5ZS1mYmVkY2E5YWE0OGMifX0sIm5iZiI6MTc1OTg1NjQ0Miwic3ViIjoic3lzdGVtOnNlcnZpY2VhY2NvdW50OmFzaWZraWJyaWE6YXNpZmtpYnJpYSJ9.SI_4ng0-qnmevNtRWADbtMjuCqmm7hh5USTJhw0JXxiWCP689MOvkwo-tZguczyJv0aMWkZfSXeWuYE1noGm1llMC2N0-Fp0P9Dz_j1PgEIQLEHwGkUO2HKagRu4CIzAjtl9m3riie-rIsCEI9cpXsciCPhuaoOs5y2eIRgKPF5qQy7xnC7jursuNCe_hvNuZj9GOZlM1TcJ7JE_9bH4RWL5XMdDTJxvxtanYGsJr57nfP5PfniEHfNa49y8XiQrZ6Xk8trHfvlZuCS7MGSJ4u01hddSpD3-owxJEtkUiWKiYdNRhv0f2PUVi5Xk1QIXsyR01SjggWejaghFDzfDBw
```

### Resources Allocated to asifkibria:
- **CPU:** 16 cores
- **RAM:** 32GB
- **GPU:** 1x NVIDIA RTX 4090 (24GB VRAM)
- **Storage:** 5 persistent volumes
- **Max Pods:** 20

### Sample GPU Pod Created:
A `gpu-workspace` pod is already running in your namespace with GPU access!

---

## 📋 How to Access (For asifkibria)

### Step 1: Open Dashboard
1. Go to: **https://dashboard.ana.farm**
2. Select **"Token"** as authentication method
3. Paste your token above
4. Click **"Sign in"**

### Step 2: Select Your Namespace
1. In the top-left, select namespace: **asifkibria**
2. You'll only see resources in your namespace

### Step 3: View Your Resources
- **Workloads > Pods:** See your running pods
- **Workloads > Deployments:** Deploy applications
- **Config and Storage > Persistent Volume Claims:** Manage storage

### Step 4: Use Your GPU Pod
Check if GPU is accessible:
```bash
kubectl exec -it gpu-workspace -n asifkibria -- nvidia-smi
```

---

## 🚀 How to Create More Colleague Accounts

### Quick Method (Use the script)

```bash
# On the server, run:
chmod +x /tmp/create-colleague-account.sh

# Create account with default resources (16 cores, 32GB RAM, 1 GPU):
/tmp/create-colleague-account.sh john

# Create account with custom resources:
/tmp/create-colleague-account.sh sarah 8 16 1    # 8 cores, 16GB RAM, 1 GPU
/tmp/create-colleague-account.sh mike 24 64 1    # 24 cores, 64GB RAM, 1 GPU
```

The script will output the token to share with that colleague.

### Manual Method

If you prefer to do it manually:

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# Replace USERNAME with colleague's name
USERNAME="newcolleague"

# 1. Create namespace
kubectl create namespace $USERNAME

# 2. Create resource quota
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: ${USERNAME}-quota
  namespace: $USERNAME
spec:
  hard:
    requests.cpu: "16"
    requests.memory: 32Gi
    requests.nvidia.com/gpu: "1"
    limits.cpu: "16"
    limits.memory: 32Gi
    limits.nvidia.com/gpu: "1"
    persistentvolumeclaims: "5"
    pods: "20"
EOF

# 3. Create service account
kubectl create serviceaccount $USERNAME -n $USERNAME

# 4. Grant permissions
kubectl create rolebinding ${USERNAME}-admin \
  --clusterrole=admin \
  --serviceaccount=${USERNAME}:${USERNAME} \
  --namespace=$USERNAME

# 5. Generate token
kubectl create token $USERNAME -n $USERNAME --duration=8760h
```

---

## 🔐 SSH Access to Server

### Option 1: Via Cloudflare Tunnel (Recommended - from anywhere)

**First time setup:**
1. Install cloudflared on your laptop:
   - Mac: `brew install cloudflare/cloudflare/cloudflared`
   - Windows: Download from https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/
   - Linux: `wget https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 && sudo mv cloudflared-linux-amd64 /usr/local/bin/cloudflared && sudo chmod +x /usr/local/bin/cloudflared`

**SSH command:**
```bash
ssh -o ProxyCommand='cloudflared access ssh --hostname %h' spacenus@ssh.ana.farm
```

Or create an alias in `~/.ssh/config`:
```
Host ana-gpu-server
    HostName ssh.ana.farm
    User spacenus
    ProxyCommand cloudflared access ssh --hostname %h
```

Then simply: `ssh ana-gpu-server`

### Option 2: Direct SSH (from local network only)

If you're on the same network (10.100.200.x):
```bash
ssh spacenus@10.100.200.50
```

---

## 📊 Example: Deploy a GPU Workload

### Via Dashboard

1. Go to **Workloads > Pods > Create**
2. Select namespace: **asifkibria**
3. Fill in:
   - Name: `my-training-job`
   - Image: `nvidia/cuda:12.2.2-devel-ubuntu22.04`
   - Command: `["python3", "/workspace/train.py"]`
4. Under **Resources**:
   - GPU: `1`
   - Memory: `16Gi`
   - CPU: `8`

### Via kubectl (if installed)

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: pytorch-training
  namespace: asifkibria
spec:
  containers:
  - name: trainer
    image: pytorch/pytorch:2.0.1-cuda11.7-cudnn8-runtime
    command: ["python3", "-c", "import torch; print(torch.cuda.is_available())"]
    resources:
      limits:
        nvidia.com/gpu: 1
        memory: 16Gi
        cpu: "8"
      requests:
        nvidia.com/gpu: 1
        memory: 8Gi
        cpu: "4"
```

Save as `training-job.yaml` and apply:
```bash
kubectl apply -f training-job.yaml
```

---

## 🔧 Common Commands

### List all colleagues' namespaces
```bash
kubectl get namespaces | grep -v "kube-\|default\|gpu-operator"
```

### Check resource usage per colleague
```bash
kubectl top pods -n asifkibria
```

### View GPU allocation
```bash
kubectl get pods -A -o=jsonpath='{range .items[*]}{.metadata.namespace}{"\t"}{.metadata.name}{"\t"}{.spec.containers[*].resources.limits.nvidia\.com/gpu}{"\n"}{end}' | grep -v "^$"
```

### Generate new token for colleague
```bash
kubectl create token asifkibria -n asifkibria --duration=8760h
```

### Delete colleague's namespace (removes all their resources)
```bash
kubectl delete namespace asifkibria
```

---

## 📝 Summary Commands for Admin

### Create new colleague account:
```bash
/tmp/create-colleague-account.sh <username> [cpu] [memory-gb] [gpu-count]
```

### View all colleague resources:
```bash
kubectl get resourcequotas -A
```

### Monitor GPU usage:
```bash
watch -n 1 'kubectl get pods -A -o wide | grep nvidia.com/gpu'
```

### Backup all configs:
```bash
kubectl get all -A -o yaml > /backup/cluster-backup-$(date +%Y%m%d).yaml
```

---

## 🎯 What Colleagues Can Do

✅ **Deploy GPU workloads** in their namespace
✅ **Access GPUs on-demand** (automatically allocated)
✅ **Create persistent storage**
✅ **View logs and metrics**
✅ **Scale workloads** up/down

❌ **Cannot access other colleagues' namespaces**
❌ **Cannot exceed their resource quota**
❌ **Cannot access cluster-wide resources**

---

## 📧 Email Template for Colleagues

```
Subject: Access to GPU Server (2x RTX 4090)

Hi [Colleague Name],

You now have access to our GPU server with 2x RTX 4090 GPUs!

Dashboard URL: https://dashboard.ana.farm
Your Token: [paste token here]

Your Resources:
- CPU: 16 cores
- RAM: 32GB
- GPU: 1x RTX 4090 (24GB VRAM)

Instructions:
1. Open https://dashboard.ana.farm
2. Select "Token" authentication
3. Paste your token
4. Select namespace: [username]
5. Deploy your ML workloads!

Documentation: [share this file]

Questions? Let me know!
```

---

Created: October 7, 2025
Server: spacenus-pulse (ana.farm)
