# Quick Reference Card

## 🚀 Most Common Operations

### User Management
```bash
# Create user
sudo create-user <username> [--cpu N] [--memory N] [--gpu N]

# List users
sudo list-users

# Edit user resources
sudo edit-user <username> [--cpu N] [--memory N] [--gpu N]

# Delete user
sudo delete-user <username>

# Generate user access guide
sudo generate-user-access <username>
```

### Portainer
```bash
# Access
https://portainer.ana.farm

# Restart if timed out
kubectl rollout restart deployment/portainer -n portainer

# Check status
kubectl get pods -n portainer
```

### Kubernetes Dashboard
```bash
# Access
https://dashboard.ana.farm

# Get user token
kubectl get secret <username>-token -n <username> -o jsonpath='{.data.token}' | base64 -d
```

### System Health
```bash
# Check GPUs
nvidia-smi

# Check K3s
kubectl get nodes
kubectl get pods --all-namespaces

# Check Cloudflare tunnel
systemctl status cloudflared

# Check storage
df -h

# View user pods
kubectl get pods -n <username>
```

### Reboot
```bash
# Safe reboot with checks
sudo safe-reboot

# Manual reboot
sudo reboot

# Check post-reboot log
cat /var/log/post-reboot-check.log
```

### Troubleshooting
```bash
# Restart Cloudflare tunnel
systemctl restart cloudflared

# Restart K3s
systemctl restart k3s

# View logs
kubectl logs -n <namespace> <pod-name>
journalctl -u cloudflared -f
```

---

## 📍 Quick Links

- **Dashboard:** https://dashboard.ana.farm
- **Portainer:** https://portainer.ana.farm
- **SSH:** ssh.ana.farm

---

## 📁 Important Files

All in `/home/spacenus/Documents/spacenus-pulse/`:

- `PHASE2_COMPLETE.md` - Complete setup summary
- `PORTAINER_MANAGEMENT.md` - Portainer guide
- `USER_MANAGEMENT.md` - User operations
- `USER_ACCESS_GUIDE.md` - User access methods
- `SECURITY_FIX.md` - Security details
- `REBOOT_SAFETY.md` - Reboot automation

---

## ⚡ Emergency Commands

```bash
# Restart everything
systemctl restart k3s
systemctl restart cloudflared
kubectl rollout restart deployment/portainer -n portainer

# Check all services
systemctl status k3s
systemctl status cloudflared
kubectl get pods --all-namespaces

# Free up disk space
kubectl delete pods --field-selector=status.phase!=Running --all-namespaces

# Force pod restart
kubectl delete pod <pod-name> -n <namespace>
```
