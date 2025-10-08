#!/bin/bash
#
# Generate Personalized Access Information for User
# Creates a ready-to-send document with all access details
#

set -e

if [ $# -eq 0 ]; then
    echo "Usage: $0 <username>"
    echo "Example: $0 asifkibria"
    exit 1
fi

USERNAME=$1
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# Check if user exists
if ! id "$USERNAME" &>/dev/null; then
    echo "Error: User $USERNAME does not exist"
    exit 1
fi

# Check if namespace exists
if ! kubectl get namespace "$USERNAME" &>/dev/null; then
    echo "Error: Namespace $USERNAME does not exist"
    exit 1
fi

# Get user info
TOKEN=$(kubectl get secret "${USERNAME}-token" -n "$USERNAME" -o jsonpath='{.data.token}' 2>/dev/null | base64 -d)
if [ -z "$TOKEN" ]; then
    echo "Warning: Token secret not found, generating temporary token..."
    TOKEN=$(kubectl create token "$USERNAME" -n "$USERNAME" --duration=8760h)
fi

# Get resource quota
QUOTA=$(kubectl describe resourcequota "${USERNAME}-quota" -n "$USERNAME" 2>/dev/null || echo "Not found")
CPU=$(echo "$QUOTA" | grep "limits.cpu" | awk '{print $2}')
MEMORY=$(echo "$QUOTA" | grep "limits.memory" | awk '{print $2}')
GPU=$(echo "$QUOTA" | grep "limits.nvidia.com/gpu" | awk '{print $2}')

# Get storage
STORAGE=$(kubectl get pv "${USERNAME}-pv" -o jsonpath='{.spec.capacity.storage}' 2>/dev/null || echo "Unknown")

# Create personalized guide
OUTPUT_FILE="/root/users/${USERNAME}-access-guide.txt"
mkdir -p /root/users

cat > "$OUTPUT_FILE" <<EOF
═══════════════════════════════════════════════════════════════
          GPU SERVER ACCESS INFORMATION
          User: $USERNAME
          Generated: $(date)
═══════════════════════════════════════════════════════════════

Hello $USERNAME!

Welcome to the GPU server. Below is everything you need to access
your dedicated resources.

═══════════════════════════════════════════════════════════════
📊 YOUR RESOURCES
═══════════════════════════════════════════════════════════════

CPU:      ${CPU} cores
Memory:   ${MEMORY}
GPU:      ${GPU}x NVIDIA RTX 4090 (24GB VRAM each)
Storage:  ${STORAGE}

These are YOUR limits. You cannot exceed them, and other users
cannot access your resources.

═══════════════════════════════════════════════════════════════
🌐 DASHBOARD ACCESS (Easiest Method)
═══════════════════════════════════════════════════════════════

URL:      https://dashboard.ana.farm

Token (copy entire string):
${TOKEN}

Steps:
1. Open: https://dashboard.ana.farm
2. Select: "Token" authentication
3. Paste the token above
4. Click "Sign In"
5. Select namespace: "${USERNAME}" (top left dropdown)

Now you can:
- Deploy pods (Workloads → Pods → Create)
- View logs
- Monitor resource usage
- Execute commands in containers

═══════════════════════════════════════════════════════════════
🔐 SSH ACCESS
═══════════════════════════════════════════════════════════════

From local network:
  ssh ${USERNAME}@10.100.200.50

Via Cloudflare (from anywhere):
  ssh -o ProxyCommand='cloudflared access ssh --hostname %h' ${USERNAME}@ssh.ana.farm

Password: (provided separately)
⚠️  Change password on first login: passwd

Your data is at: /data/${USERNAME}/
  - workspace/  (your code)
  - models/     (ML models)
  - datasets/   (training data)
  - outputs/    (results)

═══════════════════════════════════════════════════════════════
💻 KUBECTL ACCESS (Advanced)
═══════════════════════════════════════════════════════════════

For using kubectl from your local machine:

1. Install kubectl:
   Mac:    brew install kubectl
   Linux:  See https://kubernetes.io/docs/tasks/tools/

2. Create config file at ~/.kube/config-ana-farm:

apiVersion: v1
kind: Config
clusters:
- cluster:
    server: https://k8s.ana.farm
    insecure-skip-tls-verify: true
  name: ana-farm
contexts:
- context:
    cluster: ana-farm
    namespace: ${USERNAME}
    user: ${USERNAME}
  name: ana-farm
current-context: ana-farm
users:
- name: ${USERNAME}
  user:
    token: ${TOKEN}

3. Use kubectl:
   export KUBECONFIG=~/.kube/config-ana-farm
   kubectl get pods

═══════════════════════════════════════════════════════════════
🎮 EXAMPLE: Deploy GPU Pod
═══════════════════════════════════════════════════════════════

Save this as gpu-pod.yaml:

apiVersion: v1
kind: Pod
metadata:
  name: my-gpu-workspace
  namespace: ${USERNAME}
spec:
  containers:
  - name: workspace
    image: nvidia/cuda:12.2.2-devel-ubuntu22.04
    command: ["sleep", "infinity"]
    resources:
      limits:
        nvidia.com/gpu: 1
        memory: 8Gi
        cpu: "4"
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: ${USERNAME}-storage

Deploy via:
- Dashboard: Upload YAML or use Create form
- kubectl: kubectl apply -f gpu-pod.yaml

Then access:
  kubectl exec -it my-gpu-workspace -- bash
  nvidia-smi  # Check GPU

═══════════════════════════════════════════════════════════════
🚨 IMPORTANT NOTES
═══════════════════════════════════════════════════════════════

✅ What you CAN do:
   - Deploy pods in YOUR namespace
   - Use GPU (up to your limit)
   - Access your storage
   - SSH to server
   - View logs and metrics

❌ What you CANNOT do:
   - Use sudo (no root access - by design)
   - Access other users' data
   - Exceed your resource limits
   - See other namespaces

This is for SECURITY and ISOLATION. If you need something
installed system-wide, contact the admin.

═══════════════════════════════════════════════════════════════
📚 HELPFUL COMMANDS
═══════════════════════════════════════════════════════════════

Dashboard:
  https://dashboard.ana.farm

SSH:
  ssh ${USERNAME}@10.100.200.50

View your pods:
  kubectl get pods

View logs:
  kubectl logs <pod-name>

Execute in pod:
  kubectl exec -it <pod-name> -- bash

Check GPU in pod:
  kubectl exec <pod-name> -- nvidia-smi

Delete pod:
  kubectl delete pod <pod-name>

Check resource usage:
  kubectl top pods
  kubectl describe resourcequota

═══════════════════════════════════════════════════════════════
📖 DOCUMENTATION
═══════════════════════════════════════════════════════════════

Full guide: Ask admin for USER_ACCESS_GUIDE.md

Quick references:
  - Kubernetes: https://kubernetes.io/docs/reference/kubectl/cheatsheet/
  - NVIDIA CUDA: https://hub.docker.com/r/nvidia/cuda
  - PyTorch: https://pytorch.org/

═══════════════════════════════════════════════════════════════
🆘 SUPPORT
═══════════════════════════════════════════════════════════════

Issues or questions? Contact admin.

Common issues:
  - Dashboard forbidden → Check namespace selected
  - GPU not found → Check resource limits
  - Pod pending → May be waiting for GPU availability

═══════════════════════════════════════════════════════════════

Welcome aboard! 🚀
EOF

echo "✅ Access information generated:"
echo "   File: $OUTPUT_FILE"
echo ""
echo "You can send this file to the user."
echo ""
echo "To view:"
echo "  cat $OUTPUT_FILE"
echo ""
echo "To copy to clipboard (if xclip installed):"
echo "  cat $OUTPUT_FILE | xclip -selection clipboard"
echo ""
