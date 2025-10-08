# Pod Creation Tools - UI Options

## 🎯 Current Situation

**Kubernetes Dashboard** has limited pod creation:
- ❌ Basic form (can't set GPU, storage easily)
- ❌ Must write YAML manually
- ❌ Not user-friendly

**Better options exist!**

---

## 🚀 Recommended: Portainer

### Why Portainer?

✅ **Visual pod creation** - No YAML needed
✅ **Drag-and-drop** - Easy configuration
✅ **GPU support** - Visual resource limits
✅ **Templates** - Pre-configured workloads
✅ **User-friendly** - Better than Dashboard
✅ **Free** - Community Edition
✅ **Multi-user** - Integrates with your setup

### Installation

```bash
cd /home/spacenus/Documents/spacenus-pulse
sudo ./install-portainer.sh
```

### Access

After installation:
- Local: `https://10.100.200.50:30777` (example port)
- Remote: `https://portainer.ana.farm` (after Cloudflare setup)

### First Time Setup

1. Open Portainer URL
2. Create admin password
3. Select "Get Started" (already connected to K3s)
4. You're in!

### Creating a Pod in Portainer

**Step-by-step:**

1. **Navigate**: Applications → Create Application
2. **Basic Info**:
   - Name: `my-gpu-job`
   - Namespace: `asifkibria` (select from dropdown)
   - Image: `nvidia/cuda:12.2.2-devel-ubuntu22.04`
3. **Resources** (Visual sliders!):
   - CPU: 4 cores
   - Memory: 8Gi
   - GPU: Toggle "Enable" → Set limit: 1
4. **Storage** (Click "Add"):
   - Type: PersistentVolumeClaim
   - Name: `asifkibria-storage`
   - Mount: `/data`
5. **Deploy** → Click button → Done!

**No YAML needed!**

---

## 📱 Alternative Tools

### 1. Lens Desktop (User's Laptop)

**What:** Desktop app for Kubernetes
**Install:** https://k8slens.dev/
**Pros:**
- Beautiful UI
- Multi-cluster support
- Works on Mac/Windows/Linux
**Cons:**
- Users install on their machines
- Not web-based

**Usage:**
```bash
# Mac
brew install --cask lens

# Run Lens
# Add cluster with kubeconfig
# Visual pod creation wizard
```

### 2. K9s (Terminal UI)

**What:** Terminal-based Kubernetes UI
**Install:**
```bash
brew install k9s  # Mac
# or
curl -sS https://webinstall.dev/k9s | bash
```

**Pros:**
- Fast keyboard navigation
- Works over SSH
- Lightweight
**Cons:**
- Not visual (terminal)
- Learning curve

**Usage:**
```bash
ssh user@server
k9s
# Navigate with keyboard
# :pods → View pods
# :deploy → View deployments
```

### 3. Rancher (Enterprise)

**What:** Full Kubernetes platform
**Pros:**
- Complete solution
- App catalog
- Multi-cluster
**Cons:**
- Heavy (overkill for your use)
- Complex setup
- Resource intensive

**Skip this** - Too much for your needs.

---

## 📊 Comparison

| Tool | Type | User-Friendly | GPU Support | Free | Setup Time |
|------|------|---------------|-------------|------|------------|
| **K8s Dashboard** | Web | ⚠️ Medium | ❌ Manual | ✅ Yes | ✅ 0min (have it) |
| **Portainer** ⭐ | Web | ✅ High | ✅ Visual | ✅ Yes | ✅ 5min |
| **Lens** | Desktop | ✅ High | ✅ Visual | ✅ Yes | 👤 User installs |
| **K9s** | Terminal | ⚠️ Medium | ⚠️ View only | ✅ Yes | 👤 User installs |
| **Rancher** | Web | ✅ High | ✅ Visual | ✅ Yes | ❌ 30min+ |

**Best choice: Portainer** ⭐

---

## 🎨 Portainer Features

### Visual Pod Creation

**Before (Dashboard):**
```yaml
# Must write YAML:
apiVersion: v1
kind: Pod
metadata:
  name: gpu-job
  namespace: asifkibria
spec:
  containers:
  - name: cuda
    image: nvidia/cuda:12.2.2-devel-ubuntu22.04
    resources:
      limits:
        nvidia.com/gpu: 1
        memory: 8Gi
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: asifkibria-storage
```

**After (Portainer):**
```
[Fill out form] → [Click Deploy] → Done!
```

### Templates

Portainer includes pre-built templates:
- Jupyter Notebook with GPU
- PyTorch training
- TensorFlow serving
- Custom templates

Users can click → Deploy → Customize → Run

### Stack Deployment

Deploy entire applications:
```yaml
# docker-compose.yaml style
version: '3'
services:
  training:
    image: pytorch/pytorch
    deploy:
      resources:
        reservations:
          devices:
            - capabilities: [gpu]
```

Convert to Kubernetes automatically!

### User Management

Portainer has built-in users:
- Assign users to namespaces
- Set permissions per user
- Audit logs

**But** your current token-based system works too.

---

## 🛠️ Installation Guide

### Install Portainer

```bash
cd /home/spacenus/Documents/spacenus-pulse
sudo ./install-portainer.sh
```

### Add to Cloudflare Tunnel

1. **Get Portainer service IP:**
```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl get svc portainer -n portainer
```

2. **Edit Cloudflare config:**
```bash
sudo nano /etc/cloudflared/config.yml
```

Add:
```yaml
  # Portainer
  - hostname: portainer.ana.farm
    service: https://10.43.X.X:9443  # Portainer ClusterIP
    originRequest:
      noTLSVerify: true
```

3. **Add DNS in Cloudflare:**
- Go to Cloudflare dashboard
- DNS → Add record
- Type: CNAME
- Name: portainer
- Target: Your tunnel ID
- Proxy: On

4. **Restart tunnel:**
```bash
sudo systemctl restart cloudflared
```

5. **Access:**
```
https://portainer.ana.farm
```

### First Login

1. Create admin password (save it!)
2. Select "Get Started"
3. Already connected to local cluster
4. Start creating pods!

---

## 📖 User Guide: Creating Pods in Portainer

### For Your Users:

**1. Access Portainer:**
- URL: https://portainer.ana.farm
- Login: (admin gives credentials)

**2. Navigate:**
- Left menu: **Kubernetes**
- Select: **Applications**

**3. Create Application:**
- Click: **+ Add application**

**4. Fill Form:**

**Basic Settings:**
- Name: `my-gpu-job`
- Namespace: Select yours (dropdown)
- Image: `nvidia/cuda:12.2.2-devel-ubuntu22.04`

**Resources:**
- Memory: 8 GB (use slider)
- CPU: 4 cores (use slider)
- GPU: Toggle ON → Set limit: 1

**Volumes:**
- Click: **+ Add volume**
- Type: **Existing claim**
- Name: `your-username-storage`
- Mount path: `/data`

**Environment Variables** (if needed):
- Click: **+ Add variable**
- Name: `MY_VAR`
- Value: `my_value`

**5. Deploy:**
- Click: **Deploy application**
- Wait 10-30 seconds
- Application appears in list

**6. Manage:**
- Click application name
- View: Logs, Console, Stats
- Actions: Stop, Restart, Delete

---

## 🎯 Templates Example

### Create Template for ML Training

**As Admin:**

1. Go to **Custom Templates**
2. Click **+ Add template**
3. Fill in:

**Name:** GPU Training Job
**Description:** PyTorch/TensorFlow training with GPU
**Type:** Standalone
**Template:**
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: training-${USERNAME}
  namespace: ${NAMESPACE}
spec:
  containers:
  - name: trainer
    image: pytorch/pytorch:2.0.0-cuda11.7-cudnn8-runtime
    command: ["sleep", "infinity"]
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
      claimName: ${NAMESPACE}-storage
```

4. Save

**Users can then:**
- Browse templates
- Click "Deploy"
- Fill in variables
- Click "Deploy" again
- Done!

---

## 💡 Tips

### For Admins:

1. **Create templates** for common use cases
2. **Set resource defaults** in Portainer settings
3. **Enable edge agent** for monitoring
4. **Regular backups** of Portainer data

### For Users:

1. **Use templates** when available
2. **Always set resource limits** (CPU, Memory, GPU)
3. **Mount storage** for persistent data
4. **Check logs** if pod fails to start
5. **Clean up** old applications

---

## 🆘 Troubleshooting

### Portainer Won't Start

```bash
# Check pods
kubectl get pods -n portainer

# View logs
kubectl logs -n portainer deployment/portainer

# Restart
kubectl rollout restart deployment/portainer -n portainer
```

### Can't Access via Cloudflare

1. Check tunnel: `sudo systemctl status cloudflared`
2. Check config: `cat /etc/cloudflared/config.yml`
3. Check DNS in Cloudflare dashboard
4. Wait 2-3 minutes for propagation

### Users Can't See Their Namespace

Same as Dashboard - ensure:
```bash
kubectl get clusterrolebinding | grep namespace-viewer
```

---

## 📊 Portainer vs Dashboard

| Feature | Dashboard | Portainer |
|---------|-----------|-----------|
| Visual pod creation | ❌ Limited | ✅ Full |
| GPU configuration | ❌ Manual | ✅ Visual |
| Storage mounting | ❌ YAML | ✅ Click to add |
| Templates | ❌ No | ✅ Yes |
| User management | ⚠️ Tokens | ✅ Built-in |
| Resource monitoring | ✅ Yes | ✅ Better |
| Learning curve | Medium | Low |
| Setup time | 0 (have it) | 5 minutes |

**Both can coexist!** Keep Dashboard + Add Portainer.

---

## ✅ Recommendation

### Install Portainer:

```bash
sudo ./install-portainer.sh
```

### Benefits:

✅ Much easier pod creation
✅ Visual configuration
✅ Templates for common tasks
✅ Better user experience
✅ 5 minutes to install

### Keep Dashboard Too:

- Some users prefer it
- Lightweight
- Standard Kubernetes tool

**Offer both options to users!**

---

## 🚀 Quick Start

```bash
# 1. Install
cd /home/spacenus/Documents/spacenus-pulse
sudo ./install-portainer.sh

# 2. Add to Cloudflare tunnel
# (Follow script output)

# 3. Access
https://portainer.ana.farm

# 4. Create admin account

# 5. Start creating pods visually!
```

**Done!** Your users now have a much better UI for pod creation. 🎉
