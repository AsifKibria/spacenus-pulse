# User Access Guide - How to Use Your Namespace

This guide explains **exactly how** users can connect to and use their Kubernetes namespace.

---

## 🎯 Three Ways to Access Your Namespace

### Method 1: Kubernetes Dashboard (Easiest) ⭐ RECOMMENDED
### Method 2: kubectl from Your Local Machine
### Method 3: SSH + kubectl on Server

---

## 📊 Method 1: Kubernetes Dashboard (Easiest)

### Step 1: Get Your Token

The admin will provide you with:
- **Dashboard URL**: https://dashboard.ana.farm
- **Token**: A long string starting with `eyJhbGc...`

### Step 2: Login

1. Open: https://dashboard.ana.farm
2. Select: **Token**
3. Paste your token
4. Click: **Sign In**

### Step 3: Select Your Namespace

1. Top left: Click namespace dropdown
2. Select: **your-username** (e.g., `asifkibria`)
3. Now you see only your resources

### Step 4: Deploy a Pod

**Option A: Upload YAML**
1. Click **+** (top right)
2. Choose **Create from file**
3. Upload your YAML file
4. Click **Upload**

**Option B: Create from Form**
1. Navigate: **Workloads → Pods**
2. Click **+ Create**
3. Fill in the form
4. Click **Deploy**

**Example Pod YAML:**
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: my-gpu-job
  namespace: YOUR_USERNAME  # Replace with your username
spec:
  containers:
  - name: training
    image: nvidia/cuda:12.2.2-devel-ubuntu22.04
    command: ["sleep", "infinity"]
    resources:
      limits:
        nvidia.com/gpu: 1
        memory: 8Gi
        cpu: "4"
    volumeMounts:
    - name: storage
      mountPath: /data
  volumes:
  - name: storage
    persistentVolumeClaim:
      claimName: YOUR_USERNAME-storage  # Replace
```

### Step 5: Monitor Your Resources

**View Pods:**
- Navigate: **Workloads → Pods**
- See status, logs, resource usage

**View Logs:**
1. Click on pod name
2. Click **Logs** tab
3. View real-time logs

**Execute Commands:**
1. Click on pod name
2. Click **Exec** tab (top right)
3. Opens shell inside container
4. Run: `nvidia-smi` to check GPU

**View Resource Usage:**
- Navigate: **Overview**
- See CPU, Memory, GPU usage
- Check quota limits

---

## 💻 Method 2: kubectl from Your Local Machine

This allows you to use `kubectl` commands from your laptop.

### Step 1: Install kubectl

**Mac:**
```bash
brew install kubectl
```

**Linux:**
```bash
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
sudo mv kubectl /usr/local/bin/
```

**Windows:**
Download from: https://kubernetes.io/docs/tasks/tools/install-kubectl-windows/

### Step 2: Create kubeconfig File

Create file at: `~/.kube/config-ana-farm`

```yaml
apiVersion: v1
kind: Config
clusters:
- cluster:
    server: https://k8s.ana.farm
    insecure-skip-tls-verify: true  # For simplicity, use CA cert in production
  name: ana-farm
contexts:
- context:
    cluster: ana-farm
    namespace: YOUR_USERNAME  # Replace with your username
    user: YOUR_USERNAME
  name: ana-farm
current-context: ana-farm
users:
- name: YOUR_USERNAME  # Replace
  user:
    token: YOUR_TOKEN_HERE  # Paste your full token
```

**Replace:**
- `YOUR_USERNAME` with your actual username
- `YOUR_TOKEN_HERE` with your full token

### Step 3: Set Environment Variable

**Mac/Linux:**
```bash
export KUBECONFIG=~/.kube/config-ana-farm
```

**Add to ~/.bashrc or ~/.zshrc to make permanent:**
```bash
echo 'export KUBECONFIG=~/.kube/config-ana-farm' >> ~/.bashrc
source ~/.bashrc
```

### Step 4: Test Connection

```bash
kubectl get pods
# Should show pods in YOUR namespace only

kubectl get all
# Shows all your resources
```

### Step 5: Common kubectl Commands

**View resources:**
```bash
kubectl get pods                    # List pods
kubectl get deployments             # List deployments
kubectl get services                # List services
kubectl get pvc                     # List storage
```

**Deploy resources:**
```bash
kubectl apply -f my-pod.yaml        # Deploy from YAML
kubectl create -f job.yaml          # Create resource
```

**View logs:**
```bash
kubectl logs my-pod                 # View pod logs
kubectl logs -f my-pod              # Follow logs (real-time)
```

**Execute commands:**
```bash
kubectl exec -it my-pod -- bash     # Open shell in pod
kubectl exec my-pod -- nvidia-smi   # Run command
```

**Delete resources:**
```bash
kubectl delete pod my-pod           # Delete pod
kubectl delete -f my-pod.yaml       # Delete from file
```

**Describe resources:**
```bash
kubectl describe pod my-pod         # Detailed info
kubectl describe pvc my-storage     # Storage details
```

**View resource usage:**
```bash
kubectl top pods                    # CPU/Memory usage
kubectl top nodes                   # Node usage
```

---

## 🖥️ Method 3: SSH + kubectl on Server

Access the server directly and use kubectl there.

### Step 1: SSH to Server

**From local network:**
```bash
ssh YOUR_USERNAME@10.100.200.50
```

**Via Cloudflare (if configured):**
```bash
ssh -o ProxyCommand='cloudflared access ssh --hostname %h' YOUR_USERNAME@ssh.ana.farm
```

### Step 2: Create kubeconfig in Your Home

Once logged in via SSH:

```bash
# Create directory
mkdir -p ~/.kube

# Create config file
cat > ~/.kube/config <<'EOF'
apiVersion: v1
kind: Config
clusters:
- cluster:
    server: https://127.0.0.1:6443
    insecure-skip-tls-verify: true
  name: local
contexts:
- context:
    cluster: local
    namespace: YOUR_USERNAME
    user: YOUR_USERNAME
  name: local
current-context: local
users:
- name: YOUR_USERNAME
  user:
    token: YOUR_TOKEN_HERE
EOF

# Set permissions
chmod 600 ~/.kube/config
```

**Replace YOUR_USERNAME and YOUR_TOKEN_HERE**

### Step 3: Use kubectl

```bash
# Export kubeconfig
export KUBECONFIG=~/.kube/config

# Test
kubectl get pods

# Deploy
kubectl apply -f my-job.yaml
```

### Step 4: Access Your Storage

Your data is at: `/data/YOUR_USERNAME/`

```bash
# View files
ls -la /data/YOUR_USERNAME/

# Upload data
scp localfile.txt YOUR_USERNAME@server:/data/YOUR_USERNAME/

# Download data
scp YOUR_USERNAME@server:/data/YOUR_USERNAME/results.txt ./
```

---

## 🎮 Complete Example Workflow

### Scenario: Train ML Model with GPU

**1. Prepare Your Code**

On your local machine:
```bash
# Create training script
cat > train.py <<'EOF'
import torch

print(f"CUDA Available: {torch.cuda.is_available()}")
print(f"GPU Count: {torch.cuda.device_count()}")
if torch.cuda.is_available():
    print(f"GPU Name: {torch.cuda.get_device_name(0)}")

# Your training code here
EOF

# Upload to server
scp train.py YOUR_USERNAME@server:/data/YOUR_USERNAME/workspace/
```

**2. Create Dockerfile (Optional)**

```dockerfile
FROM nvidia/cuda:12.2.2-devel-ubuntu22.04

RUN apt-get update && apt-get install -y python3 python3-pip
RUN pip3 install torch torchvision

WORKDIR /workspace
COPY train.py .

CMD ["python3", "train.py"]
```

**3. Create Pod YAML**

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: ml-training
  namespace: YOUR_USERNAME
spec:
  restartPolicy: Never
  containers:
  - name: trainer
    image: nvidia/cuda:12.2.2-devel-ubuntu22.04
    command:
      - /bin/bash
      - -c
      - |
        apt-get update && apt-get install -y python3 python3-pip
        pip3 install torch torchvision
        cd /data/workspace
        python3 train.py
    resources:
      limits:
        nvidia.com/gpu: 1
        memory: 16Gi
        cpu: "8"
      requests:
        nvidia.com/gpu: 1
        memory: 8Gi
        cpu: "4"
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: YOUR_USERNAME-storage
```

**4. Deploy**

Via Dashboard:
- Upload the YAML
- Click Deploy

Via kubectl:
```bash
kubectl apply -f training-pod.yaml
```

**5. Monitor**

```bash
# Watch status
kubectl get pod ml-training -w

# View logs
kubectl logs ml-training -f

# Check GPU usage
kubectl exec ml-training -- nvidia-smi
```

**6. Get Results**

```bash
# Results are in your storage
ls /data/YOUR_USERNAME/outputs/

# Download from server
scp YOUR_USERNAME@server:/data/YOUR_USERNAME/outputs/model.pth ./
```

---

## 🔐 Security & Permissions

### What You CAN Do:

✅ **In Your Namespace:**
- Create/delete pods, deployments, services
- View logs and metrics
- Execute commands in your pods
- Use GPU (up to your limit)
- Access your storage (/data/YOUR_USERNAME)

✅ **On Server (via SSH):**
- Access your home directory
- Read/write to /data/YOUR_USERNAME
- Upload/download files
- Edit your code

### What You CANNOT Do:

❌ **System Level:**
- No `sudo` access (by design)
- Cannot install system packages
- Cannot modify other users' data
- Cannot access other namespaces

❌ **Kubernetes:**
- Cannot see other namespaces
- Cannot exceed your resource quota
- Cannot access cluster-admin features

### Why No Sudo?

- **Security**: Prevents breaking the system
- **Isolation**: Cannot access other users
- **Resource Control**: Cannot bypass GPU/CPU limits
- **Stability**: System stays predictable

### Need Something Installed?

Ask admin to:
1. Install system package (if needed by everyone)
2. Or use Docker image with package pre-installed

---

## 📊 Your Resource Limits

Check what you have:

**Via Dashboard:**
- Overview → Namespace → Resource Quotas

**Via kubectl:**
```bash
kubectl describe resourcequota
```

**Typical Allocation:**
- **CPU**: 8-16 cores
- **Memory**: 16-32GB
- **GPU**: 1-2 x RTX 4090
- **Storage**: 1-3TB

---

## 🆘 Troubleshooting

### Dashboard: "Unauthorized" or "Forbidden"

**Problem**: Token expired or wrong namespace
**Fix**:
1. Get new token from admin
2. Make sure you selected YOUR namespace (top left dropdown)

### kubectl: "connection refused"

**Problem**: Wrong server URL or token
**Fix**:
1. Check `~/.kube/config` has correct server
2. For local network: `https://10.100.200.50:6443`
3. For remote: `https://k8s.ana.farm`
4. Verify token is correct (full string)

### Pod: "Insufficient nvidia.com/gpu"

**Problem**: GPU limit reached
**Fix**:
1. Delete unused pods: `kubectl delete pod OLD_POD`
2. Check quota: `kubectl describe resourcequota`
3. Ask admin to increase limit

### Pod: "PersistentVolumeClaim not found"

**Problem**: Wrong PVC name
**Fix**:
1. Check PVC name: `kubectl get pvc`
2. Use: `YOUR_USERNAME-storage`

### SSH: Permission Denied

**Problem**: Wrong password or key
**Fix**:
1. Use password provided by admin
2. Or add your SSH key: Ask admin to add to `~/.ssh/authorized_keys`

---

## 📚 Additional Resources

**Kubernetes Docs:**
- https://kubernetes.io/docs/reference/kubectl/cheatsheet/

**NVIDIA GPU in Kubernetes:**
- https://docs.nvidia.com/datacenter/cloud-native/

**Docker Images with GPU:**
- https://hub.docker.com/r/nvidia/cuda

**PyTorch with CUDA:**
- https://pytorch.org/get-started/locally/

---

## 💡 Tips & Best Practices

1. **Always specify namespace** in YAML files
2. **Set resource limits** to avoid using all quota
3. **Use PersistentVolume** for data (not local storage in container)
4. **Save work frequently** to /data
5. **Delete old pods** when done
6. **Monitor resource usage** via Dashboard
7. **Use descriptive names** for pods/jobs
8. **Add labels** for organization

---

## 📞 Getting Help

**Can't access Dashboard?**
- Contact: admin@ana.farm

**Need more resources?**
- Ask admin to increase quota

**System issues?**
- Admin can check: `sudo list-users --detailed`

**Questions about Kubernetes?**
- Check: https://kubernetes.io/docs/

---

## ✅ Quick Start Checklist

- [ ] Received token from admin
- [ ] Can login to Dashboard: https://dashboard.ana.farm
- [ ] Selected my namespace in Dashboard
- [ ] Can view my resource quota
- [ ] Deployed first test pod
- [ ] Checked GPU works: `nvidia-smi`
- [ ] Can access my storage: /data/myusername
- [ ] Can view logs in Dashboard
- [ ] Know how to delete pods
- [ ] Know my resource limits

**Once all checked, you're ready to go!** 🚀
