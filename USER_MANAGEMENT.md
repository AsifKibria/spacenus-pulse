# GPU Server User Management Guide

Complete guide for managing multi-user GPU server with isolated environments.

## 📋 Table of Contents

1. [Installation](#installation)
2. [Creating Users](#creating-users)
3. [Deleting Users](#deleting-users)
4. [Managing Resources](#managing-resources)
5. [Viewing User Info](#viewing-user-info)
6. [Troubleshooting](#troubleshooting)

---

## 🚀 Installation

### One-Time Setup

Install the user management scripts:

```bash
sudo /tmp/install-user-management.sh
```

This installs:
- `create-user` - Create new isolated user environments
- `delete-user` - Remove users and all their resources

---

## 👤 Creating Users

### Basic Usage

Create a user with default resources (8 CPU, 16GB RAM, 1 GPU, 1TB storage):

```bash
sudo create-user john
```

### Custom Resources

Create a user with specific resource allocation:

```bash
sudo create-user jane --cpu 16 --memory 32 --gpu 2 --storage 2
```

### All Options

```bash
sudo create-user <username> [options]

Options:
  -c, --cpu       CPU cores (1-32, default: 8)
  -m, --memory    Memory in GB (1-128, default: 16)
  -g, --gpu       GPU count (0-2, default: 1)
  -s, --storage   Storage in TB (1-7, default: 1)
  -p, --password  Initial password (default: changeme123)
  -h, --help      Show help
```

### Examples

```bash
# ML Engineer with 2 GPUs
sudo create-user mleng1 --cpu 16 --memory 64 --gpu 2 --storage 3

# Data Scientist with 1 GPU
sudo create-user datasci1 --cpu 8 --memory 32 --gpu 1 --storage 2

# Developer without GPU
sudo create-user dev1 --cpu 4 --memory 16 --gpu 0 --storage 1

# Custom password
sudo create-user secure1 --password "StrongPass2025!"
```

### What Gets Created

Each user gets:

1. **Linux User Account**
   - Username: `<username>`
   - Home directory: `/home/<username>`
   - Groups: `docker`
   - SSH access enabled

2. **Isolated Storage**
   - Location: `/data/<username>`
   - Size: Configurable (default 1TB)
   - Subdirectories:
     - `workspace/` - Working directory
     - `models/` - ML models
     - `datasets/` - Training data
     - `outputs/` - Results
     - `shared/` - Shared files

3. **Kubernetes Namespace**
   - Namespace: `<username>`
   - Resource limits enforced
   - GPU scheduling enabled
   - Persistent storage mounted

4. **Access Credentials**
   - SSH password
   - Kubernetes Dashboard token (1 year validity)
   - Stored in: `/root/users/<username>-credentials.txt`

---

## 🗑️ Deleting Users

### Basic Deletion

```bash
sudo delete-user john
```

You'll be prompted to confirm by typing `DELETE`.

### Force Deletion (No Confirmation)

```bash
sudo delete-user john --force
```

### What Gets Deleted

- ✅ Linux user account and home directory
- ✅ Kubernetes namespace and all pods/services
- ✅ PersistentVolume
- ✅ All data in `/data/<username>`
- ✅ Credentials file

⚠️ **Warning**: This is permanent and cannot be undone!

---

## 📊 Managing Resources

### View Resource Quotas

Check a user's resource limits:

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl describe resourcequota <username>-quota -n <username>
```

### View Resource Usage

See current resource consumption:

```bash
kubectl top pods -n <username>
kubectl top nodes
```

### Modify Resources (Manual)

To change a user's resource limits:

1. Edit the ResourceQuota:
```bash
kubectl edit resourcequota <username>-quota -n <username>
```

2. Edit the LimitRange:
```bash
kubectl edit limitrange <username>-limits -n <username>
```

### Available Resources

**Total Server Resources:**
- CPU: 32 cores (AMD Ryzen 9 7950X)
- RAM: 128GB DDR5
- GPU: 2x NVIDIA RTX 4090 (24GB VRAM each)
- Storage: 7.3TB (on `/data`)

**Recommended Allocations:**

| User Type | CPU | RAM | GPU | Storage |
|-----------|-----|-----|-----|---------|
| Heavy ML | 16 | 64GB | 2 | 3TB |
| Standard ML | 8 | 32GB | 1 | 2TB |
| Light ML | 4 | 16GB | 1 | 1TB |
| Development | 4 | 16GB | 0 | 1TB |

---

## 📝 Viewing User Info

### List All Users

Linux users:
```bash
ls /home
```

Kubernetes namespaces:
```bash
kubectl get namespaces
```

User storage:
```bash
ls -lh /data
```

### View User Credentials

```bash
cat /root/users/<username>-credentials.txt
```

### View User's Pods

```bash
kubectl get pods -n <username>
```

### View User's Storage Usage

```bash
du -sh /data/<username>
du -sh /data/<username>/*
```

### List All Credentials

```bash
ls -lh /root/users/
```

---

## 🔧 Common Tasks

### Add SSH Public Key

Allow passwordless SSH access:

```bash
echo 'ssh-rsa AAAA...' >> /home/<username>/.ssh/authorized_keys
```

### Reset User Password

```bash
sudo passwd <username>
```

### View User's Running Pods

```bash
kubectl get pods -n <username> -o wide
```

### Access User's Pod

```bash
kubectl exec -it <pod-name> -n <username> -- bash
```

### View GPU Usage

```bash
# On host
nvidia-smi

# In user's pod
kubectl exec -it <pod-name> -n <username> -- nvidia-smi
```

### Restart User's Pod

```bash
kubectl delete pod <pod-name> -n <username>
```

---

## 🚨 Troubleshooting

### User Can't SSH

1. Check SSH service:
```bash
systemctl status ssh
```

2. Check user exists:
```bash
id <username>
```

3. Check SSH keys:
```bash
ls -la /home/<username>/.ssh/
```

### User Can't Access Dashboard

1. Generate new token:
```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl create token <username> -n <username> --duration=8760h
```

2. Check namespace exists:
```bash
kubectl get namespace <username>
```

### User's Pod Can't Access GPU

1. Check GPU availability:
```bash
kubectl describe node | grep nvidia.com/gpu
```

2. Check resource quota:
```bash
kubectl describe resourcequota <username>-quota -n <username>
```

3. Check pod GPU request:
```bash
kubectl describe pod <pod-name> -n <username> | grep -A5 Limits
```

### Storage Not Mounted

1. Check `/data` is mounted:
```bash
mountpoint /data
```

2. If not, mount it:
```bash
sudo mount --bind /media/spacenus/Volume/kubernetes-data /data
```

3. Check PVC status:
```bash
kubectl get pvc -n <username>
```

### Namespace Stuck Deleting

Force delete namespace:

```bash
kubectl delete namespace <username> --grace-period=0 --force
```

If still stuck:
```bash
kubectl get namespace <username> -o json > /tmp/ns.json
# Edit file and remove finalizers
kubectl replace --raw "/api/v1/namespaces/<username>/finalize" -f /tmp/ns.json
```

---

## 📋 Quick Reference

### Server Information

| Component | Value |
|-----------|-------|
| Dashboard | https://dashboard.ana.farm |
| SSH (local) | `ssh <user>@10.100.200.50` |
| SSH (remote) | `ssh -o ProxyCommand='cloudflared access ssh --hostname %h' <user>@ssh.ana.farm` |
| Storage | `/data/<username>` |
| Total GPUs | 2x RTX 4090 |
| Total RAM | 128GB |
| Total CPU | 32 cores |
| Total Storage | 7.3TB |

### Essential Commands

```bash
# Create user
sudo create-user john

# Create with custom resources
sudo create-user jane --cpu 16 --memory 32 --gpu 2

# Delete user
sudo delete-user john

# View user quota
kubectl describe resourcequota john-quota -n john

# View user pods
kubectl get pods -n john

# Access user pod
kubectl exec -it gpu-workspace -n john -- bash

# View GPU usage
nvidia-smi

# View storage usage
du -sh /data/john

# Reset password
sudo passwd john

# Generate new token
kubectl create token john -n john --duration=8760h
```

---

## 🔒 Security Notes

1. **Isolation**: Each user has their own Linux user, Kubernetes namespace, and storage directory
2. **Resource Limits**: Enforced at both Linux and Kubernetes levels
3. **GPU Sharing**: GPUs are shared on-demand, not locked to users
4. **Network**: Users can only access their own namespace via Dashboard
5. **SSH**: Users have full SSH access with sudo privileges (consider restricting for production)
6. **Storage**: Each user's storage is owned by their Linux user

---

## 📚 Additional Resources

- [Kubernetes Dashboard Guide](https://dashboard.ana.farm)
- [NVIDIA CUDA Documentation](https://docs.nvidia.com/cuda/)
- [K3s Documentation](https://docs.k3s.io/)
- [Cloudflare Tunnel Docs](https://developers.cloudflare.com/cloudflare-one/connections/connect-apps/)

---

## 📧 Getting Help

For issues or questions:
1. Check this guide's troubleshooting section
2. View pod logs: `kubectl logs <pod-name> -n <namespace>`
3. Check system logs: `journalctl -xe`
4. Contact server administrator

---

**Last Updated**: October 2025
**Server**: spacenus-pulse (10.100.200.50)
