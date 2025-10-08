#!/bin/bash
#
# Post-Reboot Automated Verification and Recovery
# Runs automatically after every boot
#

set -e

LOG_FILE="/var/log/post-reboot-check.log"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

exec > >(tee -a "$LOG_FILE") 2>&1

echo "════════════════════════════════════════════════════════════"
echo "Post-Reboot Check Started: $TIMESTAMP"
echo "════════════════════════════════════════════════════════════"
echo ""

# Wait for system to stabilize
echo "[1/10] Waiting for system to stabilize (60 seconds)..."
sleep 60

# Check NVIDIA
echo "[2/10] Checking NVIDIA GPUs..."
if nvidia-smi > /dev/null 2>&1; then
    echo "✅ NVIDIA GPUs detected"
    nvidia-smi --query-gpu=index,name,driver_version --format=csv,noheader
else
    echo "❌ NVIDIA GPUs not detected"
    echo "Attempting to load modules..."
    modprobe nvidia nvidia_uvm nvidia_drm nvidia_modeset || true
    sleep 5
    if nvidia-smi > /dev/null 2>&1; then
        echo "✅ NVIDIA GPUs recovered"
    else
        echo "❌ NVIDIA GPUs failed - manual intervention needed"
    fi
fi
echo ""

# Check Docker
echo "[3/10] Checking Docker..."
if systemctl is-active docker > /dev/null 2>&1; then
    echo "✅ Docker is running"
else
    echo "⚠️  Docker not running, starting..."
    systemctl start docker
    sleep 5
fi
echo ""

# Check K3s
echo "[4/10] Checking K3s..."
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
if systemctl is-active k3s > /dev/null 2>&1; then
    echo "✅ K3s is running"
else
    echo "⚠️  K3s not running, starting..."
    systemctl start k3s
    sleep 30
fi

# Wait for K3s API to be ready
echo "[5/10] Waiting for K3s API..."
for i in {1..30}; do
    if kubectl get nodes > /dev/null 2>&1; then
        echo "✅ K3s API is ready"
        break
    fi
    sleep 2
done
echo ""

# Check GPU availability in K8s
echo "[6/10] Checking GPU availability in Kubernetes..."
sleep 10  # Give GPU operator time to register GPUs
GPU_COUNT=$(kubectl describe node | grep "nvidia.com/gpu" | grep -v "Allocated" | awk '{print $2}' | head -1)
if [ -n "$GPU_COUNT" ] && [ "$GPU_COUNT" -gt 0 ]; then
    echo "✅ ${GPU_COUNT} GPU(s) available in Kubernetes"
else
    echo "⚠️  GPUs not yet available in Kubernetes (may take 2-3 minutes)"
fi
echo ""

# Check /data mount
echo "[7/10] Checking /data mount..."
if mountpoint -q /data; then
    echo "✅ /data is mounted"
    df -h /data | tail -1
else
    echo "⚠️  /data not mounted, attempting mount..."
    mount /data || echo "❌ Failed to mount /data"
fi
echo ""

# Check Cloudflare tunnel
echo "[8/10] Checking Cloudflare tunnel..."
if systemctl is-active cloudflared > /dev/null 2>&1; then
    echo "✅ Cloudflare tunnel is running"
else
    echo "⚠️  Cloudflare tunnel not running, starting..."
    systemctl start cloudflared
    sleep 5
fi
echo ""

# Check Dashboard
echo "[9/10] Checking Kubernetes Dashboard..."
sleep 20  # Give dashboard time to start
DASHBOARD_STATUS=$(kubectl get pods -n kubernetes-dashboard --field-selector=status.phase=Running 2>/dev/null | grep kubernetes-dashboard | wc -l)
if [ "$DASHBOARD_STATUS" -gt 0 ]; then
    echo "✅ Dashboard is running"
else
    echo "⚠️  Dashboard not running yet (may take 3-5 minutes after boot)"
fi
echo ""

# Restart user pods
echo "[10/10] Checking user pods..."
NAMESPACES=$(kubectl get namespaces -o json 2>/dev/null | jq -r '.items[].metadata.name' | grep -v -E 'kube-system|gpu-operator|kubernetes-dashboard|default|kube-public|kube-node-lease' || echo "")

if [ -n "$NAMESPACES" ]; then
    echo "Found user namespaces: $(echo $NAMESPACES | tr '\n' ' ')"

    for ns in $NAMESPACES; do
        POD_COUNT=$(kubectl get pods -n "$ns" --field-selector=status.phase=Running 2>/dev/null | grep -v NAME | wc -l)
        TOTAL_PODS=$(kubectl get pods -n "$ns" 2>/dev/null | grep -v NAME | wc -l)

        echo "  Namespace: $ns - Running: $POD_COUNT/$TOTAL_PODS"

        # Check if pods need restart (not running)
        if [ "$POD_COUNT" -lt "$TOTAL_PODS" ]; then
            echo "  ⚠️  Some pods not running in $ns"

            # Get failed pods
            FAILED_PODS=$(kubectl get pods -n "$ns" --field-selector=status.phase!=Running 2>/dev/null | grep -v NAME | awk '{print $1}' || echo "")

            for pod in $FAILED_PODS; do
                POD_STATUS=$(kubectl get pod "$pod" -n "$ns" -o jsonpath='{.status.phase}' 2>/dev/null || echo "Unknown")
                echo "    Pod: $pod - Status: $POD_STATUS"

                # Don't auto-restart on first boot check - log only
                # User can enable auto-restart if desired
                echo "    (Manual restart: kubectl delete pod $pod -n $ns)"
            done
        fi
    done
else
    echo "  No user namespaces found"
fi
echo ""

# Summary
echo "════════════════════════════════════════════════════════════"
echo "Post-Reboot Check Complete: $(date '+%Y-%m-%d %H:%M:%S')"
echo "════════════════════════════════════════════════════════════"
echo ""
echo "Summary:"
echo "  - NVIDIA: $(nvidia-smi > /dev/null 2>&1 && echo "✅ OK" || echo "❌ FAILED")"
echo "  - Docker: $(systemctl is-active docker > /dev/null 2>&1 && echo "✅ OK" || echo "❌ FAILED")"
echo "  - K3s: $(systemctl is-active k3s > /dev/null 2>&1 && echo "✅ OK" || echo "❌ FAILED")"
echo "  - /data: $(mountpoint -q /data && echo "✅ OK" || echo "❌ FAILED")"
echo "  - Cloudflare: $(systemctl is-active cloudflared > /dev/null 2>&1 && echo "✅ OK" || echo "❌ FAILED")"
echo ""
echo "Log saved to: $LOG_FILE"
echo ""
