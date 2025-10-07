# Complete User Setup Guide
## Linux Users + Kubernetes + Persistent Storage

---

## Overview

Each colleague gets:
- ✅ **Linux user account** (SSH access)
- ✅ **1TB persistent storage** (accessible via SSH and Kubernetes)
- ✅ **Kubernetes namespace** (GPU workloads)
- ✅ **Resource limits** (16 cores, 32GB RAM, 1 GPU)
- ✅ **Complete isolation** from other users

---

## Quick Setup (2 commands)

### Step 1: Set up storage base (ONE TIME ONLY)

```bash
sudo /tmp/setup-storage-base.sh
```

This mounts the 7.3TB disk to `/data` for user storage.

### Step 2: Create user account

```bash
sudo /tmp/setup-complete-user-system.sh
```

This creates everything for `asifkibria` (default username in script).

To create for a different user, edit the script first:
```bash
nano /tmp/setup-complete-user-system.sh
# Change line: USERNAME="asifkibria" to USERNAME="john"
```

---

## What Gets Created

### 1. Linux User Account

| Item | Value |
|------|-------|
| Username | `asifkibria` |
| Home directory | `/home/asifkibria` |
| Default password | `changeme123` ⚠️ |
| Groups | `sudo`, `docker` |
| Shell | `/bin/bash` |

**User should change password on first login:**
```bash
ssh asifkibria@10.100.200.50
passwd  # Change password
```

### 2. Persistent Storage (1TB)

**Storage locations:**

```
/data/asifkibria/               ← 1TB total
├── workspace/                  ← Active work
├── models/                     ← ML models
├── datasets/                   ← Training data
└── outputs/                    ← Results
```

**Access methods:**
- **Via SSH:** Direct file access at `/data/asifkibria/`
- **Via Kubernetes pods:** Mounted at `/data` in all pods
- **Via Dashboard:** Through deployed applications

### 3. Kubernetes Resources

```yaml
Namespace: asifkibria
├── PersistentVolume: 1TB (maps to /data/asifkibria)
├── PersistentVolumeClaim: 1TB
├── ResourceQuota:
│   ├── CPU: 16 cores
│   ├── RAM: 32GB
│   └── GPU: 1x RTX 4090
├── ServiceAccount: asifkibria
└── RoleBinding: admin (namespace-scoped)
```

### 4. GPU Workspace Pod

A pre-configured pod with:
- NVIDIA CUDA 12.2
- GPU access
- 1TB storage mounted at `/data`
- Development tools

---

## Access Methods

### Method 1: SSH (Direct Shell Access)

**From local network:**
```bash
ssh asifkibria@10.100.200.50
```

**Via Cloudflare Tunnel (from anywhere):**
```bash
ssh -o ProxyCommand='cloudflared access ssh --hostname %h' asifkibria@ssh.ana.farm
```

**What they can do via SSH:**
- Access their 1TB storage: `cd /data/asifkibria`
- Use Docker: `docker run --gpus all nvidia/cuda nvidia-smi`
- Use kubectl: `kubectl get pods -n asifkibria`
- Transfer files: `scp`, `rsync`, etc.

### Method 2: Dashboard (Web GUI)

**URL:** https://dashboard.ana.farm

**Token:** (generated during setup, valid 1 year)

**What they can do:**
- Deploy GPU workloads
- View logs and metrics
- Manage pods and services
- Access storage through applications

### Method 3: kubectl (Remote Kubernetes Access)

Users can install `kubectl` on their laptop and access the cluster remotely.

---

## SSH Key Setup (Recommended)

### For asifkibria to add their SSH key:

**On their laptop:**
```bash
# Generate SSH key (if they don't have one)
ssh-keygen -t ed25519 -C "asif@example.com"

# Copy public key
cat ~/.ssh/id_ed25519.pub
```

**On the server (as root):**
```bash
# Add their public key
echo "ssh-ed25519 AAAA...their_public_key... asif@laptop" >> /home/asifkibria/.ssh/authorized_keys
```

**Now they can SSH without password:**
```bash
ssh asifkibria@10.100.200.50
```

---

## Storage Usage Examples

### Example 1: Upload Dataset via SSH

**On asifkibria's laptop:**
```bash
# Upload 100GB dataset
rsync -avP --progress ./my-dataset/ asifkibria@10.100.200.50:/data/asifkibria/datasets/my-dataset/
```

### Example 2: Access Storage in Kubernetes Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: training-job
  namespace: asifkibria
spec:
  containers:
  - name: trainer
    image: pytorch/pytorch:2.0.1-cuda11.7-cudnn8-runtime
    command: ["python3", "/data/workspace/train.py"]
    volumeMounts:
    - name: storage
      mountPath: /data
    resources:
      limits:
        nvidia.com/gpu: 1
  volumes:
  - name: storage
    persistentVolumeClaim:
      claimName: asifkibria-storage
```

**The pod can:**
- Read datasets from `/data/datasets/`
- Write outputs to `/data/outputs/`
- Load models from `/data/models/`

### Example 3: Share Storage Between SSH and Kubernetes

1. **Upload via SSH:**
```bash
scp model.pth asifkibria@10.100.200.50:/data/asifkibria/models/
```

2. **Use in Kubernetes pod:**
```bash
kubectl exec -it gpu-workspace -n asifkibria -- ls /data/models/
# Shows: model.pth
```

Same storage, accessible both ways!

---

## Creating Additional Users

### Quick Method:

```bash
# Edit username in script
nano /tmp/setup-complete-user-system.sh
# Change: USERNAME="asifkibria" to USERNAME="john"

# Run setup
sudo /tmp/setup-complete-user-system.sh
```

### Create Multiple Users Script:

```bash
#!/bin/bash
USERS=("john" "sarah" "mike")

for user in "${USERS[@]}"; do
    echo "Creating user: $user"
    sed -i "s/USERNAME=\".*\"/USERNAME=\"$user\"/" /tmp/setup-complete-user-system.sh
    /tmp/setup-complete-user-system.sh
    echo "✅ $user created"
    echo ""
done
```

---

## User Comparison Table

| Feature | Root Access | User (asifkibria) | Kubernetes Only |
|---------|-------------|-------------------|-----------------|
| SSH access | ✅ Full server | ✅ Own home + /data | ❌ No SSH |
| Storage | ✅ All disks | ✅ 1TB dedicated | ✅ 1TB via pods |
| Docker | ✅ All containers | ✅ Own containers | ❌ Via K8s only |
| GPU | ✅ Direct access | ✅ Via Docker/K8s | ✅ Via K8s only |
| kubectl | ✅ All namespaces | ✅ Own namespace | ✅ Own namespace |
| Dashboard | ✅ Admin view | ✅ Namespace view | ✅ Namespace view |
| sudo | ✅ Yes | ✅ Yes (optional) | ❌ No |

---

## Security & Isolation

### What Each User Can Access:

✅ **Own home directory:** `/home/asifkibria/`
✅ **Own storage:** `/data/asifkibria/` (1TB)
✅ **Own namespace:** `asifkibria` in Kubernetes
✅ **Own Docker containers**
✅ **Shared resources:** GPU (on-demand), Docker images

❌ **Cannot access:**
- Other users' home directories
- Other users' `/data/` folders
- Other users' Kubernetes namespaces
- Other users' Docker containers
- System files (unless sudo)

### File Permissions:

```bash
ls -la /data/
drwxr-xr-x  asifkibria asifkibria  /data/asifkibria/
drwxr-xr-x  john       john        /data/john/
drwxr-xr-x  sarah      sarah       /data/sarah/
```

Each user owns their own directory.

---

## Monitoring & Management

### Check all users:
```bash
ls -la /data/
```

### Check storage usage per user:
```bash
du -sh /data/*/
# Output:
# 450G    /data/asifkibria/
# 230G    /data/john/
# 120G    /data/sarah/
```

### Check Kubernetes resource usage:
```bash
kubectl top pods -n asifkibria
kubectl top pods -n john
kubectl top pods -n sarah
```

### View all namespaces:
```bash
kubectl get namespaces | grep -v "kube-\|default"
```

---

## Troubleshooting

### User can't SSH

**Check SSH service:**
```bash
sudo systemctl status ssh
```

**Check user exists:**
```bash
id asifkibria
```

**Check password:**
```bash
sudo passwd asifkibria
```

### Storage not visible in pod

**Check PVC status:**
```bash
kubectl get pvc -n asifkibria
```

**Check PV binding:**
```bash
kubectl get pv | grep asifkibria
```

**Check mount in pod:**
```bash
kubectl exec -it gpu-workspace -n asifkibria -- df -h /data
```

### Storage full

**Check disk usage:**
```bash
df -h /data
du -sh /data/asifkibria/
```

**Clean up:**
```bash
# As the user
ssh asifkibria@10.100.200.50
rm -rf /data/asifkibria/outputs/old-runs/
```

---

## Email Template for New Users

```
Subject: Access to GPU Server (ana.farm)

Hi [Name],

You now have access to our GPU server with 2x RTX 4090 GPUs!

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🔐 SSH ACCESS
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
From office network:
  ssh asifkibria@10.100.200.50

From anywhere (after Cloudflare setup):
  ssh -o ProxyCommand='cloudflared access ssh --hostname %h' asifkibria@ssh.ana.farm

Temporary password: changeme123
⚠️ Change it immediately: passwd

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🌐 WEB DASHBOARD
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
URL: https://dashboard.ana.farm
Token: [paste token here]

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
💾 YOUR RESOURCES
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
CPU: 16 cores
RAM: 32GB
GPU: 1x RTX 4090 (24GB VRAM)
Storage: 1TB at /data/asifkibria/

Storage structure:
  /data/asifkibria/workspace/   ← Your work
  /data/asifkibria/models/      ← ML models
  /data/asifkibria/datasets/    ← Training data
  /data/asifkibria/outputs/     ← Results

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📚 DOCUMENTATION
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[Link to this document]

Questions? Let me know!
```

---

## Summary Commands

| Task | Command |
|------|---------|
| Setup storage base | `sudo /tmp/setup-storage-base.sh` |
| Create new user | Edit username in script, then `sudo /tmp/setup-complete-user-system.sh` |
| Add SSH key | `echo "ssh-rsa AAAA..." >> /home/username/.ssh/authorized_keys` |
| Reset password | `sudo passwd username` |
| Check storage usage | `du -sh /data/username/` |
| View user's pods | `kubectl get pods -n username` |
| Generate new token | `kubectl create token username -n username --duration=8760h` |
| Delete user | `sudo userdel -r username && kubectl delete namespace username` |

---

Created: October 7, 2025
Server: spacenus-pulse (ana.farm)
Storage: 7.3TB available for users
