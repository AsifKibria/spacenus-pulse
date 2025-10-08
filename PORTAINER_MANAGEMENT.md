# Portainer Management Guide

## 🔄 Restart Portainer

Portainer times out for security if not initialized within 5 minutes.

### Restart Command:

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl rollout restart deployment/portainer -n portainer
```

Wait 10-20 seconds, then access again.

---

## 🚀 Quick Access

**Local (testing):**
```
https://10.100.200.50:30779
```

**Remote (via Cloudflare):**
```
https://portainer.ana.farm
```

---

## 🔐 First Time Setup

**Must be done within 5 minutes of starting!**

1. Open Portainer URL
2. Create admin password (12+ characters)
3. Click "Create user"
4. Select "Get Started"
5. Done!

**If you miss the 5-minute window:**
- Portainer locks for security
- Restart it: `kubectl rollout restart deployment/portainer -n portainer`
- Try again

---

## 🛠️ Common Management Commands

### Check Status

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# View pods
kubectl get pods -n portainer

# View logs
kubectl logs -n portainer deployment/portainer

# View service
kubectl get svc -n portainer
```

### Restart

```bash
# Restart deployment
kubectl rollout restart deployment/portainer -n portainer

# Delete pod (will recreate)
kubectl delete pod -n portainer -l app=portainer
```

### Check Resource Usage

```bash
kubectl top pod -n portainer
```

### View Events

```bash
kubectl get events -n portainer --sort-by='.lastTimestamp'
```

---

## 🔧 Troubleshooting

### Issue: "Timed out for security purposes"

**Cause:** Didn't create admin account within 5 minutes

**Fix:**
```bash
kubectl rollout restart deployment/portainer -n portainer
# Wait 20 seconds
# Open Portainer URL immediately
# Create admin account within 5 minutes
```

### Issue: Can't Access via Cloudflare

**Check:**
1. Cloudflare tunnel running: `sudo systemctl status cloudflared`
2. DNS record exists: Check Cloudflare dashboard
3. Config correct: `cat /etc/cloudflared/config.yml | grep portainer`

**Restart tunnel:**
```bash
sudo systemctl restart cloudflared
```

### Issue: Pod Stuck in Pending

```bash
# Check why
kubectl describe pod -n portainer

# Common causes:
# - Not enough resources
# - PVC not bound
```

### Issue: CrashLoopBackOff

```bash
# View logs
kubectl logs -n portainer deployment/portainer

# Delete and recreate
kubectl delete namespace portainer
./install-portainer.sh
```

---

## 🔑 Password Reset

If you forget the admin password:

### Method 1: Reset via CLI

```bash
# Not available in Community Edition
# Must delete and reinstall
```

### Method 2: Reinstall (loses data)

```bash
# Delete Portainer
kubectl delete namespace portainer

# Reinstall
cd /home/spacenus/Documents/spacenus-pulse
sudo ./install-portainer.sh

# Setup again with new password
```

### Method 3: Backup and Restore

```bash
# Get admin password hash
kubectl exec -n portainer deployment/portainer -- cat /data/portainer.db

# Complex - better to reinstall
```

**Recommendation:** Write down admin password somewhere safe!

---

## 📊 Monitoring

### Resource Usage

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# CPU and Memory
kubectl top pod -n portainer

# Storage
kubectl exec -n portainer deployment/portainer -- df -h /data
```

### Access Logs

```bash
# Real-time logs
kubectl logs -f -n portainer deployment/portainer

# Last 100 lines
kubectl logs --tail=100 -n portainer deployment/portainer
```

---

## 🔐 Security

### Change Admin Password

1. Login to Portainer
2. Click: User icon (top right)
3. Click: My account
4. Change password
5. Save

### Add More Admin Users

1. Settings → Users
2. Add user
3. Set as administrator
4. Save

### Disable Timeout (Not Recommended)

Cannot be disabled - security feature.

---

## 🗑️ Uninstall Portainer

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# Delete namespace (removes everything)
kubectl delete namespace portainer

# Remove from Cloudflare config
sudo nano /etc/cloudflared/config.yml
# Remove portainer section
sudo systemctl restart cloudflared

# Delete DNS record in Cloudflare dashboard
```

---

## 🔄 Update Portainer

### Check Current Version

```bash
kubectl get deployment portainer -n portainer -o jsonpath='{.spec.template.spec.containers[0].image}'
```

### Update to Latest

```bash
# Delete old version
kubectl delete namespace portainer

# Install latest
cd /home/spacenus/Documents/spacenus-pulse
sudo ./install-portainer.sh
```

**Note:** This loses all Portainer settings and users. Backup first if needed.

---

## 💾 Backup Portainer Data

### Manual Backup

```bash
# Copy Portainer database
kubectl exec -n portainer deployment/portainer -- tar czf /tmp/portainer-backup.tar.gz /data

# Download backup
kubectl cp portainer/$(kubectl get pod -n portainer -l app=portainer -o jsonpath='{.items[0].metadata.name}'):/tmp/portainer-backup.tar.gz ./portainer-backup.tar.gz
```

### Restore Backup

```bash
# Upload backup
kubectl cp ./portainer-backup.tar.gz portainer/$(kubectl get pod -n portainer -l app=portainer -o jsonpath='{.items[0].metadata.name}'):/tmp/

# Extract
kubectl exec -n portainer deployment/portainer -- tar xzf /tmp/portainer-backup.tar.gz -C /

# Restart
kubectl rollout restart deployment/portainer -n portainer
```

---

## 📋 Quick Reference

### Essential Commands

```bash
# Restart Portainer
kubectl rollout restart deployment/portainer -n portainer

# Check status
kubectl get pods -n portainer

# View logs
kubectl logs -n portainer deployment/portainer

# Access locally
https://10.100.200.50:30779

# Access remotely
https://portainer.ana.farm

# Check service
kubectl get svc -n portainer
```

### Service Details

- **Namespace:** portainer
- **Service Name:** portainer
- **Ports:** 9443 (HTTPS), 9000 (HTTP)
- **NodePorts:** 30779 (HTTPS), 30777 (HTTP)
- **ClusterIP:** 10.43.122.217

---

## ⚠️ Important Notes

1. **5-Minute Setup Window**
   - Must create admin account within 5 minutes
   - Otherwise, restart required

2. **No Password Recovery**
   - Community Edition has no password reset
   - Write down admin password!

3. **Data Persistence**
   - Data stored in pod (not persistent by default)
   - Deleting namespace = losing data
   - Consider adding PersistentVolume for production

4. **Resource Usage**
   - Lightweight: ~100MB RAM
   - Minimal CPU usage

5. **Cloudflare Access**
   - No authentication layer by default
   - Anyone with URL can access
   - Consider adding Cloudflare Access policy

---

## 🎯 Best Practices

1. **Set Strong Admin Password**
   - 16+ characters
   - Save in password manager

2. **Create Additional Admin Users**
   - Don't share main admin account
   - One account per admin

3. **Regular Backups**
   - Backup before major changes
   - Test restore process

4. **Monitor Resource Usage**
   - Check `kubectl top pod -n portainer`
   - Alert if high usage

5. **Keep Updated**
   - Check for new versions monthly
   - Read changelog before updating

---

## 🆘 Emergency Recovery

### Portainer Won't Start

```bash
# 1. Delete pod
kubectl delete pod -n portainer -l app=portainer

# 2. Wait for recreation
kubectl get pods -n portainer -w

# 3. If still failing, check logs
kubectl logs -n portainer deployment/portainer

# 4. Nuclear option - reinstall
kubectl delete namespace portainer
sudo ./install-portainer.sh
```

### Lost All Access

```bash
# If locked out completely:
kubectl delete namespace portainer
sudo ./install-portainer.sh
# Setup admin account immediately (within 5 min)
```

---

## ✅ Current Setup

**Installed:** Yes
**Version:** CE 2.19 (or latest)
**Namespace:** portainer
**Access:** https://portainer.ana.farm
**Status:** ✅ Running

**Next Steps:**
1. Open https://portainer.ana.farm
2. Create admin password (within 5 minutes!)
3. Click "Get Started"
4. Start creating pods visually

**Admin Credentials:** (Set by you on first access)
