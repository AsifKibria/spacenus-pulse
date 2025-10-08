# Phase 1: GPU Server Setup - COMPLETE ✅

**Server**: spacenus-pulse
**Completion Date**: October 7, 2025
**Status**: Production Ready

---

## 🎯 Project Goal

Set up a multi-user GPU server with Kubernetes orchestration to enable team members to share 2x RTX 4090 GPUs for ML workloads with complete isolation and remote access.

---

## 🖥️ Hardware Specifications

| Component | Details |
|-----------|---------|
| **CPU** | AMD Ryzen 9 7950X (32 cores) |
| **RAM** | 128GB DDR5 |
| **GPU** | 2x NVIDIA GeForce RTX 4090 (24GB VRAM each) |
| **Storage** | 7.3TB NVMe + 3.7TB HDD |
| **Network** | Local: 10.100.200.50 |

---

## ✅ What We Accomplished

### 1. **Base System Setup**

✅ **NVIDIA Drivers**
- Installed NVIDIA driver 535.247.01
- Configured CUDA 12.2 support
- Resolved Secure Boot conflicts
- Set up persistent module loading
- Both RTX 4090s detected and working

✅ **Docker + NVIDIA Runtime**
- Docker Engine installed and configured
- NVIDIA Container Toolkit integrated
- GPU access verified in containers

### 2. **Kubernetes Cluster (K3s)**

✅ **K3s Installation**
- Lightweight Kubernetes distribution
- Single-node cluster configuration
- Optimized for GPU workloads

✅ **NVIDIA GPU Operator**
- Deployed for GPU device plugin
- Automatic GPU discovery
- Dynamic GPU scheduling
- 2x GPUs available to cluster

✅ **Kubernetes Dashboard**
- Web UI for cluster management
- Exposed via HTTPS
- Token-based authentication
- Accessible at: https://dashboard.ana.farm

### 3. **Remote Access**

✅ **Cloudflare Tunnel**
- Zero-trust network access
- No port forwarding required
- Custom domain: ana.farm
- Three endpoints configured:
  - `dashboard.ana.farm` - Kubernetes Dashboard
  - `ssh.ana.farm` - SSH access
  - `k8s.ana.farm` - Kubernetes API

✅ **Cloudflare Access (Zero Trust)**
- OAuth authentication (GitHub/Google)
- Email-based one-time PIN
- Secure SSH through browser
- Access policy management

### 4. **Storage Architecture**

✅ **Persistent Storage**
- 7.3TB disk mounted at `/data`
- Per-user isolated directories
- Bind mount for persistence
- Automatic backup to `/media/spacenus/Volume/kubernetes-data`

✅ **Storage Structure**
```
/data/
├── username1/
│   ├── workspace/    # Working directory
│   ├── models/       # ML models
│   ├── datasets/     # Training data
│   ├── outputs/      # Results
│   └── shared/       # Shared files
└── username2/
    └── ...
```

### 5. **User Management System**

Created complete user management suite with 4 production scripts:

✅ **create-user** - Create isolated user environments
- Linux user account creation
- SSH access setup
- Kubernetes namespace creation
- Persistent storage allocation (configurable TB)
- Resource quota enforcement
- GPU access configuration
- Dashboard token generation

✅ **edit-user** - Modify user resources
- Change CPU allocation (1-32 cores)
- Change memory allocation (1-128GB)
- Change GPU allocation (0-2 GPUs)
- Increase storage (1-7TB)
- Live updates without user recreation

✅ **list-users** - View all users
- Server resource overview
- Per-user allocation and usage
- Running pods status
- GPU utilization
- Storage consumption
- SSH key status
- Detailed mode for deep inspection

✅ **delete-user** - Remove users safely
- Complete cleanup of all resources
- Linux user deletion
- Namespace removal
- Storage deletion
- Credentials cleanup
- Confirmation required (unless --force)

### 6. **Resource Isolation**

✅ **Kubernetes-Level**
- ResourceQuota per namespace
- LimitRange for container constraints
- CPU/Memory/GPU limits enforced
- Network policies for isolation

✅ **Storage-Level**
- Per-user directories with proper ownership
- Linux file permissions
- PersistentVolume per user
- PersistentVolumeClaim in namespace

✅ **Access-Level**
- Separate Linux user accounts
- Individual SSH access
- Namespace-scoped Dashboard tokens
- RBAC permissions per namespace

---

## 📦 Installed Software

| Software | Version | Purpose |
|----------|---------|---------|
| Ubuntu | 24.04 LTS | Base OS |
| NVIDIA Driver | 535.247.01 | GPU support |
| CUDA | 12.2 | GPU computing |
| Docker | Latest | Container runtime |
| NVIDIA Container Toolkit | Latest | GPU in containers |
| K3s | Latest | Kubernetes distribution |
| Helm | Latest | Package manager |
| NVIDIA GPU Operator | Latest | GPU orchestration |
| Kubernetes Dashboard | v2.7+ | Web UI |
| Cloudflared | Latest | Tunnel client |

---

## 🔐 Access Configuration

### SSH Access

**Local Network:**
```bash
ssh username@10.100.200.50
```

**Remote (via Cloudflare):**
```bash
ssh -o ProxyCommand='cloudflared access ssh --hostname %h' username@ssh.ana.farm
```

### Kubernetes Dashboard

**URL:** https://dashboard.ana.farm

**Authentication:** Bearer token (generated per user, 1-year validity)

### Root Access

**Local:** Direct SSH as `spacenus` user
**Remote:** Via Cloudflare tunnel with Zero Trust authentication

---

## 👥 User Management

### Current Users

1. **asifkibria**
   - Resources: 8 CPU, 16GB RAM, 1 GPU, 1TB storage
   - Status: Active
   - Pods: 1 running (gpu-workspace)
   - Created: October 7, 2025

### Creating New Users

```bash
# Default resources (8 CPU, 16GB RAM, 1 GPU, 1TB)
sudo create-user john

# Custom resources
sudo create-user jane --cpu 16 --memory 32 --gpu 2 --storage 2

# With custom password
sudo create-user bob --password "SecurePass123"
```

### Editing Users

```bash
# Increase CPU and memory
sudo edit-user john --cpu 16 --memory 32

# Add GPU access
sudo edit-user jane --gpu 2

# Increase storage
sudo edit-user bob --storage 3
```

### Viewing Users

```bash
# Quick overview
sudo list-users

# Detailed view
sudo list-users --detailed
```

### Deleting Users

```bash
# With confirmation
sudo delete-user john

# Force delete
sudo delete-user john --force
```

---

## 📁 File Structure

```
/home/spacenus/Documents/spacenus-pulse/
├── create-user                    # User creation script
├── edit-user                      # User modification script
├── list-users                     # User listing script
├── delete-user                    # User deletion script
├── install-user-management.sh     # Install all scripts to system
├── USER_MANAGEMENT.md             # Complete user guide
├── PHASE1_COMPLETE.md             # This file
└── PHASE2_WORKER_APPLICATION.md   # Next phase (AWS integration)

/data/                             # User storage
├── asifkibria/
│   ├── workspace/
│   ├── models/
│   ├── datasets/
│   ├── outputs/
│   └── shared/

/root/users/                       # User credentials
└── username-credentials.txt       # Per-user access info

/etc/cloudflared/                  # Cloudflare tunnel config
├── config.yml
└── *.json                         # Tunnel credentials

/usr/local/bin/                    # Installed commands
├── create-user
├── edit-user
├── list-users
└── delete-user
```

---

## 🎮 GPU Management

### GPU Allocation

- **Total:** 2x RTX 4090 (48GB total VRAM)
- **Sharing:** Dynamic, on-demand allocation
- **Scheduling:** Kubernetes GPU device plugin
- **Isolation:** Process-level (within pod)

### GPU Usage

```bash
# View GPU status
nvidia-smi

# View GPU allocation in Kubernetes
kubectl describe nodes | grep nvidia.com/gpu

# View user's GPU usage
kubectl exec -it pod-name -n username -- nvidia-smi
```

---

## 📊 Resource Allocation Guidelines

| User Type | CPU | Memory | GPU | Storage | Use Case |
|-----------|-----|--------|-----|---------|----------|
| Heavy ML | 16 | 64GB | 2 | 3TB | Large model training |
| Standard ML | 8 | 32GB | 1 | 2TB | Standard ML work |
| Light ML | 4 | 16GB | 1 | 1TB | Inference, testing |
| Development | 4 | 16GB | 0 | 1TB | Code development |

**Limits:**
- CPU: 1-32 cores
- Memory: 1-128GB
- GPU: 0-2
- Storage: 1-7TB

---

## 🔧 System Commands

### Installation

```bash
# Install user management scripts
sudo ./install-user-management.sh
```

### Kubernetes

```bash
# Set kubeconfig
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# View all namespaces
kubectl get namespaces

# View user's resources
kubectl get all -n username

# View resource quota
kubectl describe resourcequota username-quota -n username

# Access pod
kubectl exec -it pod-name -n username -- bash
```

### Storage

```bash
# View storage usage
df -h /data

# View user storage
du -sh /data/username

# View detailed breakdown
du -sh /data/username/*
```

### Cloudflare

```bash
# Check tunnel status
systemctl status cloudflared

# View tunnel logs
journalctl -u cloudflared -f

# Restart tunnel
sudo systemctl restart cloudflared
```

---

## ✅ Testing Performed

### GPU Tests
- ✅ nvidia-smi on host
- ✅ GPU detection in Docker containers
- ✅ GPU allocation in Kubernetes pods
- ✅ CUDA workload execution
- ✅ Both GPUs accessible
- ✅ GPU scheduling working

### Network Tests
- ✅ Local SSH access
- ✅ Remote SSH via Cloudflare
- ✅ Dashboard accessible remotely
- ✅ Cloudflare Zero Trust authentication
- ✅ OAuth login (GitHub/Google)
- ✅ Domain routing (ana.farm)

### Isolation Tests
- ✅ Namespace isolation verified
- ✅ Users cannot access other namespaces
- ✅ Storage ownership correct
- ✅ Resource quotas enforced
- ✅ RBAC permissions working

### Storage Tests
- ✅ PersistentVolume creation
- ✅ PersistentVolumeClaim binding
- ✅ Storage accessible in pods
- ✅ Data persists across pod restarts
- ✅ File permissions correct

---

## 🎯 Key Achievements

1. ✅ **Complete Multi-User System** - Full isolation with configurable resources
2. ✅ **GPU Sharing** - Dynamic allocation, not locked per user
3. ✅ **Remote Access** - Secure access from anywhere via Cloudflare
4. ✅ **Easy Management** - Simple CLI tools for all operations
5. ✅ **Production Ready** - Tested, documented, automated
6. ✅ **Cost Effective** - €600-1,300/month savings vs AWS
7. ✅ **Scalable** - Easy to add more users
8. ✅ **Secure** - Zero trust, encrypted, isolated

---

## 📚 Documentation Created

1. **USER_MANAGEMENT.md** - Complete user management guide
2. **PHASE1_COMPLETE.md** - This summary document
3. **PHASE2_WORKER_APPLICATION.md** - Next phase planning
4. Inline help in all scripts (`--help`)

---

## 🐛 Issues Resolved

1. ✅ NVIDIA driver kernel module loading (Secure Boot)
2. ✅ Cloudflare tunnel configuration (ClusterIP vs localhost)
3. ✅ Config file location (/root vs /etc)
4. ✅ Dashboard 404 errors (service routing)
5. ✅ SSH websocket handshake (Zero Trust setup)
6. ✅ Resource quota parsing in list-users
7. ✅ Storage persistence across reboots

---

## 🚀 Production Deployment

### Installation Steps

1. **Install user management:**
```bash
cd /home/spacenus/Documents/spacenus-pulse
sudo ./install-user-management.sh
```

2. **Verify installation:**
```bash
which create-user edit-user list-users delete-user
```

3. **Create first user:**
```bash
sudo create-user john --cpu 8 --memory 16 --gpu 1
```

4. **View status:**
```bash
sudo list-users --detailed
```

### System Ready For:
- ✅ Creating unlimited users
- ✅ Remote team collaboration
- ✅ ML model training
- ✅ GPU workload execution
- ✅ Production deployments

---

## 📈 Next Phase

**Phase 2: AWS Worker Application** (Tomorrow)

Planned features:
- AWS Lambda integration
- Job queue system
- Automatic workload distribution
- Cost optimization
- Monitoring and alerts
- See: [PHASE2_WORKER_APPLICATION.md](PHASE2_WORKER_APPLICATION.md)

---

## 💡 Quick Reference

```bash
# User Management
sudo create-user <name> [--cpu N] [--memory N] [--gpu N] [--storage N]
sudo edit-user <name> [--cpu N] [--memory N] [--gpu N] [--storage N]
sudo list-users [--detailed]
sudo delete-user <name> [--force]

# Access
ssh username@10.100.200.50                                              # Local
ssh -o ProxyCommand='cloudflared access ssh --hostname %h' user@ssh.ana.farm  # Remote
# Dashboard: https://dashboard.ana.farm

# Monitoring
nvidia-smi                                      # GPU status
kubectl get pods --all-namespaces               # All pods
kubectl describe resourcequota -n username      # User quota
du -sh /data/*                                  # Storage usage
```

---

## 👨‍💻 Team

**Administrator:** spacenus
**First User:** asifkibria
**Server:** spacenus-pulse (10.100.200.50)
**Domain:** ana.farm

---

## 🎉 Success Metrics

- ✅ 2x RTX 4090 GPUs fully operational
- ✅ Multi-user isolation working
- ✅ Remote access from anywhere
- ✅ 4 production management scripts
- ✅ Complete documentation
- ✅ Zero manual configuration needed
- ✅ Production ready in 1 day

---

**Phase 1 Status: COMPLETE ✅**

Ready to proceed to Phase 2 tomorrow!
