# How Users Access Their Namespaces - Complete Guide

## 🎯 Summary

Users can access their Kubernetes namespace in **3 ways**:

1. **🌐 Dashboard** (Easiest - Web UI)
2. **💻 kubectl** (Advanced - Command line from local machine)
3. **🖥️ SSH + kubectl** (On server)

All methods give full control over their namespace only.

---

## ✅ What's Already Set Up

### For Each User, You've Created:

✅ **Linux Account**
- Username: `asifkibria`, `john`, etc.
- Home: `/home/username`
- Storage: `/data/username` (1TB+)
- SSH access: ✅ Working

✅ **Kubernetes Namespace**
- Namespace: `username`
- ServiceAccount: `username`
- Token: Persistent (in secret)
- RBAC: Admin role in their namespace

✅ **Resources**
- CPU/Memory/GPU quota
- PersistentVolumeClaim
- Isolated environment

---

## 🚀 How to Give Users Access

### Step 1: Generate Access Info

After creating a user, run:

```bash
sudo generate-user-access asifkibria
```

This creates: `/root/users/asifkibria-access-guide.txt`

### Step 2: Send to User

```bash
# View the file
cat /root/users/asifkibria-access-guide.txt

# Email or send to user
```

The file contains:
- ✅ Dashboard URL and token
- ✅ SSH instructions
- ✅ kubectl config
- ✅ Example pod YAML
- ✅ Common commands
- ✅ Troubleshooting

---

## 🌐 Method 1: Dashboard (Recommended for Most Users)

### What Users Do:

1. **Open**: https://dashboard.ana.farm
2. **Login**: Paste their token
3. **Select namespace**: Their username (top left)
4. **Create resources**: Click + button, upload YAML

### Capabilities:

✅ Deploy pods/deployments
✅ View logs in real-time
✅ Execute commands in containers
✅ Monitor resource usage
✅ Check GPU availability
✅ Manage storage
✅ All via web interface

### Example: Deploy GPU Pod

Via Dashboard UI:
1. Click **+ Create**
2. Paste YAML:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: gpu-test
  namespace: asifkibria
spec:
  containers:
  - name: cuda
    image: nvidia/cuda:12.2.2-devel-ubuntu22.04
    command: ["sleep", "infinity"]
    resources:
      limits:
        nvidia.com/gpu: 1
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: asifkibria-storage
```
3. Click **Upload**
4. Pod starts with GPU access

---

## 💻 Method 2: kubectl from Local Machine

### What Users Do:

1. **Install kubectl** on their laptop
2. **Create kubeconfig** with their token
3. **Run kubectl commands** remotely

### Configuration:

File: `~/.kube/config-ana-farm`

```yaml
apiVersion: v1
kind: Config
clusters:
- cluster:
    server: https://k8s.ana.farm  # Your server
    insecure-skip-tls-verify: true
  name: ana-farm
contexts:
- context:
    cluster: ana-farm
    namespace: asifkibria  # Their namespace
    user: asifkibria
  name: ana-farm
current-context: ana-farm
users:
- name: asifkibria
  user:
    token: eyJhbGc...  # Their token
```

### Usage:

```bash
export KUBECONFIG=~/.kube/config-ana-farm

kubectl get pods
kubectl apply -f my-job.yaml
kubectl logs my-pod -f
kubectl exec -it my-pod -- bash
```

---

## 🖥️ Method 3: SSH + kubectl on Server

### What Users Do:

1. **SSH to server**:
```bash
ssh asifkibria@10.100.200.50
```

2. **Create kubeconfig** in their home:
```bash
mkdir -p ~/.kube
cat > ~/.kube/config <<EOF
# Config with their token
EOF
```

3. **Use kubectl**:
```bash
export KUBECONFIG=~/.kube/config
kubectl get pods
```

### Advantage:

- Can access `/data/username` directly
- Upload/download files via scp/sftp
- Edit code on server
- Then deploy with kubectl

---

## 🔐 Security Model (How Isolation Works)

### What Each User Sees:

**In Dashboard:**
- ✅ Only their namespace in dropdown
- ✅ Only their pods, services, etc.
- ❌ Cannot see other namespaces
- ❌ Cannot see cluster-wide resources

**Via kubectl:**
- ✅ Default namespace: theirs
- ✅ Full control in their namespace
- ❌ `kubectl get pods -n other-user` → Forbidden
- ❌ `kubectl get nodes` → Forbidden (unless we allow)

**Via SSH:**
- ✅ Can access `/data/username`
- ❌ Cannot access `/data/other-user` (file permissions)
- ❌ No sudo (cannot become root)
- ✅ Can run Docker (if in docker group) but should use K8s

### RBAC Enforcement:

```yaml
# Each user has RoleBinding:
kind: RoleBinding
metadata:
  name: asifkibria-admin
  namespace: asifkibria
roleRef:
  kind: ClusterRole
  name: admin  # Full control
subjects:
- kind: ServiceAccount
  name: asifkibria
  namespace: asifkibria
```

This gives:
- ✅ Full admin in THEIR namespace
- ❌ Zero access to other namespaces
- ❌ No cluster-admin rights

---

## 📊 What Users Can Do in Their Namespace

### Full Control:

✅ **Pods**: Create, delete, view logs, exec
✅ **Deployments**: Deploy applications
✅ **Services**: Expose applications
✅ **Jobs/CronJobs**: Run batch workloads
✅ **ConfigMaps/Secrets**: Store configuration
✅ **PersistentVolumeClaims**: Request storage
✅ **Resource Quotas**: View their limits

### Cannot Do:

❌ Exceed resource quota
❌ Request more than 1-2 GPUs (per quota)
❌ Create PersistentVolumes (admins only)
❌ Modify namespace
❌ See other namespaces

---

## 🎮 Complete User Workflow Example

### Scenario: Train ML Model

**1. User prepares code locally:**
```bash
# On user's laptop
cat > train.py <<EOF
import torch
print(f"GPU: {torch.cuda.get_device_name(0)}")
# Training code...
EOF
```

**2. Upload to server:**
```bash
scp train.py asifkibria@server:/data/asifkibria/workspace/
```

**3. Create pod YAML:**
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: training
  namespace: asifkibria
spec:
  restartPolicy: Never
  containers:
  - name: trainer
    image: pytorch/pytorch:2.0.0-cuda11.7-cudnn8-runtime
    command: ["python", "/data/workspace/train.py"]
    resources:
      limits:
        nvidia.com/gpu: 1
        memory: 16Gi
        cpu: "8"
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: asifkibria-storage
```

**4. Deploy via Dashboard:**
- Upload YAML
- Click Deploy
- Pod starts with GPU

**5. Monitor:**
- View logs in Dashboard
- Or: `kubectl logs training -f`
- Check GPU: `kubectl exec training -- nvidia-smi`

**6. Get results:**
```bash
scp asifkibria@server:/data/asifkibria/outputs/model.pth ./
```

**All done in isolated environment!**

---

## 🆘 Common Issues & Solutions

### Issue: "Forbidden" in Dashboard

**Cause**: Wrong namespace selected
**Fix**:
1. Top left dropdown
2. Select YOUR namespace (username)
3. Refresh

### Issue: "Insufficient nvidia.com/gpu"

**Cause**: GPU quota exceeded
**Fix**:
1. `kubectl get pods` - find old pods
2. `kubectl delete pod old-pod`
3. Retry

### Issue: kubectl "Unauthorized"

**Cause**: Wrong or expired token
**Fix**:
1. Get new token: `sudo generate-user-access username`
2. Update kubeconfig
3. Retry

### Issue: Pod "PVC not found"

**Cause**: Wrong PVC name
**Fix**: Use `username-storage` (e.g., `asifkibria-storage`)

---

## 📋 Admin Tools for User Management

### Generate Access Info:

```bash
sudo generate-user-access asifkibria
# Creates: /root/users/asifkibria-access-guide.txt
```

### View All Users:

```bash
sudo list-users --detailed
```

Shows:
- Resources allocated
- Resources used
- Running pods
- Storage usage

### Check User's Permissions:

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl auth can-i --list --namespace=asifkibria \
  --as=system:serviceaccount:asifkibria:asifkibria
```

### Get User's Token:

```bash
kubectl get secret asifkibria-token -n asifkibria \
  -o jsonpath='{.data.token}' | base64 -d
```

### Verify User Isolation:

```bash
# Try to access another namespace (should fail)
kubectl get pods -n john \
  --as=system:serviceaccount:asifkibria:asifkibria
# Result: Error: Forbidden
```

---

## 🎯 Best Practices for Users

### 1. **Always Specify Namespace**
```yaml
metadata:
  namespace: YOUR_USERNAME  # Always include!
```

### 2. **Set Resource Limits**
```yaml
resources:
  limits:
    nvidia.com/gpu: 1  # Don't be greedy
    memory: 8Gi        # Leave room for others
```

### 3. **Use Persistent Storage**
```yaml
volumeMounts:
- name: data
  mountPath: /data  # Always mount your storage
```

### 4. **Delete Old Pods**
```bash
kubectl delete pod old-job  # Free up resources
```

### 5. **Monitor Usage**
```bash
kubectl top pods  # Check resource usage
```

---

## 📚 Documentation for Users

### What to Send:

1. **Access Guide**: `/root/users/username-access-guide.txt`
   - Generated by: `sudo generate-user-access username`
   - Contains: Token, URLs, examples

2. **Full Guide**: `USER_ACCESS_GUIDE.md`
   - Detailed instructions
   - Troubleshooting
   - Examples

3. **Quick Start**:
   - Dashboard URL: https://dashboard.ana.farm
   - Token: (from access guide)
   - Storage: /data/username
   - Namespace: username

---

## ✅ Summary

### Users Get:

✅ **Web Access**: Dashboard at https://dashboard.ana.farm
✅ **CLI Access**: kubectl from their machine
✅ **SSH Access**: Direct server access
✅ **Storage**: /data/username (1TB+)
✅ **GPU**: Up to quota (1-2 GPUs)
✅ **Isolation**: Cannot see/access others

### Security:

✅ **Namespace isolation**: Via RBAC
✅ **Storage isolation**: Via file permissions
✅ **Resource limits**: Via ResourceQuota
✅ **No sudo**: Cannot break system
✅ **Token-based**: No shared passwords

### Admin Workflow:

1. `sudo create-user john --cpu 16 --memory 32 --gpu 1`
2. `sudo generate-user-access john`
3. Send `/root/users/john-access-guide.txt` to user
4. User logs in and starts working
5. Monitor: `sudo list-users --detailed`

**It just works!** 🚀
