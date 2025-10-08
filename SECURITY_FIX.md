# Security Issues & Fixes

## 🚨 Critical Security Problems Found

### Problem 1: Users Have Root Access (sudo)

**Current Situation:**
```bash
$ groups asifkibria
asifkibria : asifkibria sudo docker
                        ^^^^ DANGEROUS!
```

**What This Means:**
- ❌ User can become root: `sudo su`
- ❌ User can install anything: `sudo apt install`
- ❌ User can access other users' data
- ❌ User can break the entire system
- ❌ User can bypass Kubernetes resource limits
- ❌ User can access GPU directly (bypass allocation)

**Real Example:**
```bash
# User SSH into server
ssh asifkibria@server

# Becomes root (SHOULD NOT BE POSSIBLE!)
sudo su

# Can now do anything:
rm -rf /data/john  # Delete other user's data
apt install bitcoin-miner  # Mine crypto
docker run --gpus all  # Bypass K8s GPU limits
```

**This defeats the entire purpose of isolation!**

---

### Problem 2: ServiceAccount Secrets Not Created

**Current Situation:**
```bash
$ kubectl get serviceaccount asifkibria -n asifkibria
NAME         SECRETS   AGE
asifkibria   0         19h
             ^ No secret!
```

**What This Means:**
- Kubernetes 1.24+ doesn't auto-create secrets
- Tokens must be manually created
- ServiceAccount exists but can't authenticate to Dashboard properly

---

## ✅ Solutions

### Fix 1: Remove Sudo Access

**Change:**
```bash
# OLD (INSECURE):
usermod -aG sudo,docker "$USERNAME"

# NEW (SECURE):
usermod -aG docker "$USERNAME"
# No sudo group!
```

**What Users CAN Do:**
- ✅ SSH into server
- ✅ Access their home directory
- ✅ Run Docker containers (via docker group)
- ✅ Use kubectl with their token
- ✅ Access their namespace only

**What Users CANNOT Do:**
- ❌ Become root
- ❌ Install system packages
- ❌ Access other users' data
- ❌ Modify system configuration
- ❌ Bypass resource limits

---

### Fix 2: Create ServiceAccount Secret

**Add to user creation:**
```yaml
# Create Secret for ServiceAccount
apiVersion: v1
kind: Secret
metadata:
  name: ${USERNAME}-token
  namespace: ${USERNAME}
  annotations:
    kubernetes.io/service-account.name: ${USERNAME}
type: kubernetes.io/service-account-token
```

This creates a proper secret that:
- ✅ Is automatically populated with token
- ✅ Works with Dashboard
- ✅ Persists across restarts
- ✅ Can be retrieved anytime

---

### Fix 3: Limited Docker Access

**Current Issue:**
Users in `docker` group can still do dangerous things:

```bash
# Bypass resource limits
docker run --gpus all nvidia/cuda  # Use all GPUs!

# Access host filesystem
docker run -v /:/host ubuntu  # Mount entire host!

# Run privileged containers
docker run --privileged ubuntu  # Full system access!
```

**Solutions:**

**Option A: Remove Docker Group** (Most Secure)
- Users only use Kubernetes
- No direct Docker access
- All workloads go through K8s resource limits

**Option B: Keep Docker but Document Risks**
- Users can still bypass limits
- Rely on trust
- Monitor usage

**Option C: Docker Authorization Plugin** (Complex)
- Restrict docker commands
- Requires additional setup

**Recommendation: Option A (no Docker group)**

---

## 🔒 Recommended Security Model

### User Access Levels:

**1. Admin (spacenus):**
- Full sudo access
- Can create/delete users
- System management

**2. Regular Users (asifkibria, john, etc.):**
- SSH access (limited shell)
- Kubernetes access (their namespace only)
- Storage access (their directory only)
- NO sudo
- NO direct Docker (optional)

### What Users Should Do:

**For GPU workloads:**
```bash
# SSH into server
ssh asifkibria@server

# Use kubectl to deploy pods
kubectl apply -f my-gpu-job.yaml

# Or use Dashboard
# https://dashboard.ana.farm
```

**NOT:**
```bash
# DON'T give sudo access
sudo docker run --gpus all  # INSECURE!
```

---

## 🛠️ How to Fix Existing Users

### Fix asifkibria (Already Created):

```bash
# 1. Remove from sudo group
sudo deluser asifkibria sudo

# 2. Verify
groups asifkibria
# Should show: asifkibria : asifkibria docker

# 3. (Optional) Remove from docker too
sudo deluser asifkibria docker
# Now: asifkibria : asifkibria

# 4. Create ServiceAccount secret
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

kubectl apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: asifkibria-token
  namespace: asifkibria
  annotations:
    kubernetes.io/service-account.name: asifkibria
type: kubernetes.io/service-account-token
EOF

# 5. Get new token
kubectl get secret asifkibria-token -n asifkibria -o jsonpath='{.data.token}' | base64 -d

# 6. Give new token to user
```

---

## 📋 Updated User Creation Flow

### Secure User Creation:

```bash
# 1. Create Linux user (NO SUDO)
useradd -m -s /bin/bash username
echo "username:password" | chpasswd
# NO: usermod -aG sudo  ← Remove this!

# 2. Create storage
mkdir -p /data/username
chown username:username /data/username

# 3. Setup SSH
mkdir -p /home/username/.ssh
chmod 700 /home/username/.ssh

# 4. Create Kubernetes resources
kubectl create namespace username
kubectl create serviceaccount username -n username

# 5. Create ServiceAccount Secret (NEW!)
kubectl apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: username-token
  namespace: username
  annotations:
    kubernetes.io/service-account.name: username
type: kubernetes.io/service-account-token
EOF

# 6. Create RBAC
kubectl create rolebinding username-admin \
  --clusterrole=admin \
  --serviceaccount=username:username \
  --namespace=username

# 7. Get token from secret
kubectl get secret username-token -n username \
  -o jsonpath='{.data.token}' | base64 -d
```

---

## 🎯 Security Checklist

### Per-User Isolation:

- [x] Separate Linux user account
- [x] Separate home directory
- [x] Separate storage directory (/data/username)
- [x] Separate Kubernetes namespace
- [x] Resource quotas enforced
- [ ] **NO sudo access** ← FIX THIS!
- [ ] **ServiceAccount secret created** ← FIX THIS!
- [ ] Optional: NO docker group

### System-Wide:

- [x] SSH enabled
- [x] Firewall configured (implicit)
- [x] Storage mounted read-only where needed
- [x] Kubernetes RBAC enabled
- [ ] Audit logging (optional)
- [ ] Network policies (optional)

---

## 🚀 Implementation

### Step 1: Fix Existing Users

Run:
```bash
cd /home/spacenus/Documents/spacenus-pulse
sudo ./fix-user-security.sh
```

### Step 2: Update create-user Script

The updated script will:
- ✅ NOT add users to sudo group
- ✅ Create ServiceAccount secrets
- ✅ Generate proper tokens
- ✅ Document security model

### Step 3: Educate Users

Users need to know:
- They don't have sudo (explain why)
- How to use Kubernetes for workloads
- How to access Dashboard
- How to deploy pods

---

## 📚 User Workflow (Secure)

### How Users Should Work:

**1. SSH Access:**
```bash
ssh asifkibria@server

# Can do:
- cd /data/asifkibria  # Access their data
- ls /data/asifkibria  # View files
- vim /data/asifkibria/code.py  # Edit files

# Cannot do:
- sudo anything  # No sudo!
- cd /data/john  # No access (permissions)
- docker run  # No docker (if removed from group)
```

**2. Kubernetes Access:**
```bash
# Option A: Dashboard (Easiest)
# Visit: https://dashboard.ana.farm
# Login with token
# Deploy pods via GUI

# Option B: kubectl (Advanced)
# Install kubectl locally
kubectl --token=<their-token> \
  --server=https://k8s.ana.farm \
  --namespace=asifkibria \
  get pods
```

**3. Deploy GPU Workload:**
```yaml
# my-job.yaml
apiVersion: v1
kind: Pod
metadata:
  name: my-ml-job
  namespace: asifkibria
spec:
  containers:
  - name: training
    image: nvidia/cuda:12.2.2-devel-ubuntu22.04
    command: ["python", "/data/train.py"]
    resources:
      limits:
        nvidia.com/gpu: 1
    volumeMounts:
    - name: storage
      mountPath: /data
  volumes:
  - name: storage
    persistentVolumeClaim:
      claimName: asifkibria-storage
```

**Deploy via:**
```bash
# Via Dashboard: Upload YAML
# Or via kubectl
kubectl apply -f my-job.yaml
```

---

## ⚠️ Trade-offs

### Removing Sudo:

**Pros:**
- ✅ True isolation
- ✅ Cannot break system
- ✅ Cannot access other users
- ✅ Resource limits enforced
- ✅ Predictable behavior

**Cons:**
- ❌ Users cannot install packages
- ❌ Slightly less flexible
- ❌ Requires Docker images with tools pre-installed

**Solution:** Provide base Docker images with common tools

---

### Removing Docker Group:

**Pros:**
- ✅ Cannot bypass Kubernetes limits
- ✅ Cannot mount host filesystem
- ✅ Forced to use Kubernetes (proper isolation)

**Cons:**
- ❌ Less convenient for quick tests
- ❌ Must use Kubernetes for everything

**Recommendation:**
- Development/Testing: Keep docker group
- Production: Remove docker group

---

## 🎯 Final Recommendation

**For Production Multi-User System:**

1. **Remove sudo from all users** ← Critical!
2. **Create ServiceAccount secrets** ← Critical!
3. **Remove docker group** ← Recommended
4. **Provide base Docker images** with common tools
5. **Document user workflow** clearly
6. **Monitor resource usage**

**This gives you:**
- ✅ True isolation
- ✅ Security
- ✅ Resource enforcement
- ✅ Predictable behavior
- ✅ No user can break system

**Current state is INSECURE for multi-user!**
