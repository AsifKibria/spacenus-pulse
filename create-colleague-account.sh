#!/bin/bash
set -e

# USAGE: ./create-colleague-account.sh <username> <cpu-cores> <memory-gb> <gpu-count>
# Example: ./create-colleague-account.sh john 8 16 1

USERNAME=$1
CPU_CORES=${2:-16}
MEMORY_GB=${3:-32}
GPU_COUNT=${4:-1}

if [ -z "$USERNAME" ]; then
    echo "Usage: $0 <username> [cpu-cores] [memory-gb] [gpu-count]"
    echo ""
    echo "Examples:"
    echo "  $0 john              # Default: 16 cores, 32GB RAM, 1 GPU"
    echo "  $0 sarah 8 16 1      # 8 cores, 16GB RAM, 1 GPU"
    echo "  $0 mike 24 64 1      # 24 cores, 64GB RAM, 1 GPU"
    exit 1
fi

export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

echo "=========================================="
echo "Creating Account for: $USERNAME"
echo "=========================================="
echo ""
echo "Resources:"
echo "  CPU: ${CPU_CORES} cores"
echo "  RAM: ${MEMORY_GB}Gi"
echo "  GPU: ${GPU_COUNT}x RTX 4090"
echo ""

# Create namespace
kubectl create namespace $USERNAME

# Create resource quota
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: ${USERNAME}-quota
  namespace: $USERNAME
spec:
  hard:
    requests.cpu: "${CPU_CORES}"
    requests.memory: ${MEMORY_GB}Gi
    requests.nvidia.com/gpu: "${GPU_COUNT}"
    limits.cpu: "${CPU_CORES}"
    limits.memory: ${MEMORY_GB}Gi
    limits.nvidia.com/gpu: "${GPU_COUNT}"
    persistentvolumeclaims: "5"
    pods: "20"
EOF

# Create limit ranges
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: LimitRange
metadata:
  name: ${USERNAME}-limits
  namespace: $USERNAME
spec:
  limits:
  - max:
      cpu: "${CPU_CORES}"
      memory: ${MEMORY_GB}Gi
      nvidia.com/gpu: "${GPU_COUNT}"
    min:
      cpu: "100m"
      memory: 128Mi
    default:
      cpu: "2"
      memory: 4Gi
    defaultRequest:
      cpu: "1"
      memory: 2Gi
    type: Container
EOF

# Create service account
kubectl create serviceaccount $USERNAME -n $USERNAME

# Grant admin access to their namespace
kubectl create rolebinding ${USERNAME}-admin \
  --clusterrole=admin \
  --serviceaccount=${USERNAME}:${USERNAME} \
  --namespace=$USERNAME

# Generate access token
TOKEN=$(kubectl create token $USERNAME -n $USERNAME --duration=8760h)

echo ""
echo "=========================================="
echo "✅ Account Created for: $USERNAME"
echo "=========================================="
echo ""
echo "📧 Share this with $USERNAME:"
echo ""
echo "Dashboard URL: https://dashboard.ana.farm"
echo ""
echo "Login Token (valid 1 year):"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "$TOKEN"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "📊 Your Resources:"
echo "  - CPU: ${CPU_CORES} cores"
echo "  - RAM: ${MEMORY_GB}GB"
echo "  - GPU: ${GPU_COUNT}x RTX 4090"
echo "  - Storage: 5 volumes"
echo ""
echo "📝 Instructions for $USERNAME:"
echo "  1. Go to https://dashboard.ana.farm"
echo "  2. Select 'Token' authentication"
echo "  3. Paste your token"
echo "  4. Select namespace: $USERNAME"
echo "  5. Deploy your workloads!"
echo ""
