#!/bin/bash
set -e

echo "==========================================="
echo "Complete Setup: Storage + User (asifkibria)"
echo "==========================================="
echo ""

# STEP 1: Setup Storage Base
echo "STEP 1: Setting up base storage..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

SOURCE_DISK="/media/spacenus/Volume"  # 7.3TB disk
DATA_BASE="/data"

# Create base /data directory
mkdir -p "$DATA_BASE"
echo "✅ Created $DATA_BASE"

# Create data directory on the big disk
mkdir -p "$SOURCE_DISK/kubernetes-data"
echo "✅ Created $SOURCE_DISK/kubernetes-data"

# Bind mount to /data
if ! grep -q "$DATA_BASE" /etc/fstab; then
    echo "$SOURCE_DISK/kubernetes-data $DATA_BASE none bind 0 0" >> /etc/fstab
    echo "✅ Added to /etc/fstab for persistence"
else
    echo "✅ Already in /etc/fstab"
fi

# Mount it
mount --bind "$SOURCE_DISK/kubernetes-data" "$DATA_BASE" 2>/dev/null || echo "✅ Already mounted"

echo ""
echo "Storage base setup complete!"
df -h "$DATA_BASE" | tail -1
echo ""

# STEP 2: Create Complete User Account
echo "STEP 2: Creating user account for asifkibria..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

USERNAME="asifkibria"
STORAGE_SIZE="4T"
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# Install SSH server
echo "Installing SSH server..."
apt-get update -qq
apt-get install -y openssh-server
systemctl enable ssh
systemctl start ssh
echo "✅ SSH server running"
echo ""

# Create user if doesn't exist
if id "$USERNAME" &>/dev/null; then
    echo "User $USERNAME already exists"
else
    useradd -m -s /bin/bash "$USERNAME"
    echo "✅ User $USERNAME created"
fi

# Set default password
echo "$USERNAME:Spacenusapp2025" | chpasswd
echo "⚠️  Default password set: Spacenusapp2025"

# Add to docker and sudo groups
usermod -aG docker "$USERNAME" 2>/dev/null || echo "Docker group not available"
usermod -aG sudo "$USERNAME"
echo "✅ Added to sudo and docker groups"
echo ""

# Create storage directories
echo "Setting up storage for $USERNAME..."
mkdir -p "$DATA_BASE/$USERNAME"
chown "$USERNAME:$USERNAME" "$DATA_BASE/$USERNAME"
chmod 755 "$DATA_BASE/$USERNAME"

# Create subdirectories
mkdir -p "$DATA_BASE/$USERNAME/workspace"
mkdir -p "$DATA_BASE/$USERNAME/models"
mkdir -p "$DATA_BASE/$USERNAME/datasets"
mkdir -p "$DATA_BASE/$USERNAME/outputs"

chown -R "$USERNAME:$USERNAME" "$DATA_BASE/$USERNAME"

echo "✅ Storage directories created at: $DATA_BASE/$USERNAME"
echo "   - workspace/"
echo "   - models/"
echo "   - datasets/"
echo "   - outputs/"
echo ""

# Setup SSH keys
echo "Setting up SSH keys..."
mkdir -p /home/$USERNAME/.ssh
chmod 700 /home/$USERNAME/.ssh
chown "$USERNAME:$USERNAME" /home/$USERNAME/.ssh

touch /home/$USERNAME/.ssh/authorized_keys
chmod 600 /home/$USERNAME/.ssh/authorized_keys
chown "$USERNAME:$USERNAME" /home/$USERNAME/.ssh/authorized_keys

echo "✅ SSH directory created"
echo ""

# Create Kubernetes namespace with persistent storage
echo "Setting up Kubernetes namespace with storage..."

# Create namespace
kubectl create namespace "$USERNAME" 2>/dev/null || echo "Namespace exists"

# Create PersistentVolume
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: PersistentVolume
metadata:
  name: ${USERNAME}-pv
spec:
  capacity:
    storage: ${STORAGE_SIZE}
  accessModes:
    - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  storageClassName: local-storage
  hostPath:
    path: ${DATA_BASE}/${USERNAME}
    type: DirectoryOrCreate
EOF

# Create PersistentVolumeClaim
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: ${USERNAME}-storage
  namespace: ${USERNAME}
spec:
  accessModes:
    - ReadWriteOnce
  storageClassName: local-storage
  resources:
    requests:
      storage: ${STORAGE_SIZE}
  volumeName: ${USERNAME}-pv
EOF

# Create resource quota
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: ${USERNAME}-quota
  namespace: ${USERNAME}
spec:
  hard:
    requests.cpu: "16"
    requests.memory: 32Gi
    requests.nvidia.com/gpu: "2"
    limits.cpu: "16"
    limits.memory: 78Gi
    limits.nvidia.com/gpu: "2"
    persistentvolumeclaims: "5"
    pods: "20"
EOF

# Create service account
kubectl create serviceaccount "$USERNAME" -n "$USERNAME" 2>/dev/null || echo "SA exists"

# Grant permissions
kubectl create rolebinding ${USERNAME}-admin \
  --clusterrole=admin \
  --serviceaccount=${USERNAME}:${USERNAME} \
  --namespace="$USERNAME" 2>/dev/null || echo "Role binding exists"

echo "✅ Kubernetes namespace created with 1TB persistent storage"
echo ""

# Create GPU Pod with Persistent Storage
echo "Creating GPU workspace pod..."

cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: gpu-workspace
  namespace: ${USERNAME}
spec:
  serviceAccountName: ${USERNAME}
  containers:
  - name: workspace
    image: nvidia/cuda:12.2.2-devel-ubuntu22.04
    command: ["sleep", "infinity"]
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
    - name: persistent-storage
      mountPath: /data
  volumes:
  - name: persistent-storage
    persistentVolumeClaim:
      claimName: ${USERNAME}-storage
EOF

echo "✅ GPU pod created with persistent storage mounted at /data"
echo ""

# Generate token
echo "Generating access credentials..."
KUBE_TOKEN=$(kubectl create token "$USERNAME" -n "$USERNAME" --duration=8760h)

echo ""
echo "==========================================="
echo "✅ SETUP COMPLETE FOR: $USERNAME"
echo "==========================================="
echo ""
echo "📧 SHARE THIS WITH $USERNAME:"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🌐 WEB ACCESS (Dashboard)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "URL: https://dashboard.ana.farm"
echo "Token: $KUBE_TOKEN"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔐 SSH ACCESS"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "From local network:"
echo "  ssh ${USERNAME}@10.100.200.50"
echo ""
echo "Via Cloudflare (after Zero Trust setup):"
echo "  ssh -o ProxyCommand='cloudflared access ssh --hostname %h' ${USERNAME}@ssh.ana.farm"
echo ""
echo "Default password: changeme123"
echo "⚠️  CHANGE PASSWORD ON FIRST LOGIN:"
echo "  passwd"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "💾 STORAGE"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Via SSH:"
echo "  Location: ${DATA_BASE}/${USERNAME}"
echo "  Size: 1TB"
echo "  Subdirectories:"
echo "    - workspace/  (your work)"
echo "    - models/     (ML models)"
echo "    - datasets/   (training data)"
echo "    - outputs/    (results)"
echo ""
echo "In Kubernetes pods:"
echo "  Mounted at: /data"
echo "  Same 1TB storage accessible in all your pods"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🎮 RESOURCES"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "CPU: 16 cores"
echo "RAM: 32GB"
echo "GPU: 1x RTX 4090 (24GB VRAM)"
echo "Storage: 1TB persistent"
echo ""
echo "==========================================="
echo ""
echo "📝 ADMIN NOTES:"
echo ""
echo "To add SSH key for $USERNAME:"
echo "  echo 'ssh-rsa AAAA...' >> /home/${USERNAME}/.ssh/authorized_keys"
echo ""
echo "To reset password:"
echo "  sudo passwd $USERNAME"
echo ""
echo "To view their storage:"
echo "  ls -lh ${DATA_BASE}/${USERNAME}"
echo ""
