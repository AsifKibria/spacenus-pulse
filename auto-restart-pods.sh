#!/bin/bash
#
# Automated User Pod Restart After Reboot
# Optional: Enable this if you want user pods to auto-restart
#

set -e

export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
LOG_FILE="/var/log/auto-restart-pods.log"

exec > >(tee -a "$LOG_FILE") 2>&1

echo "════════════════════════════════════════════════════════════"
echo "Auto Pod Restart: $(date '+%Y-%m-%d %H:%M:%S')"
echo "════════════════════════════════════════════════════════════"
echo ""

# Wait for K3s and GPU operator to be fully ready
echo "Waiting for system to be ready (120 seconds)..."
sleep 120

# Check if GPUs are available
GPU_COUNT=$(kubectl describe node | grep "nvidia.com/gpu" | grep -v "Allocated" | awk '{print $2}' | head -1 || echo "0")
if [ "$GPU_COUNT" -eq 0 ]; then
    echo "⚠️  GPUs not available yet, waiting 60 more seconds..."
    sleep 60
    GPU_COUNT=$(kubectl describe node | grep "nvidia.com/gpu" | grep -v "Allocated" | awk '{print $2}' | head -1 || echo "0")
fi

echo "GPU count available: $GPU_COUNT"
echo ""

# Get user namespaces
NAMESPACES=$(kubectl get namespaces -o json 2>/dev/null | jq -r '.items[].metadata.name' | grep -v -E 'kube-system|gpu-operator|kubernetes-dashboard|default|kube-public|kube-node-lease' || echo "")

if [ -z "$NAMESPACES" ]; then
    echo "No user namespaces found. Nothing to restart."
    exit 0
fi

echo "Found user namespaces:"
echo "$NAMESPACES"
echo ""

# Restart pods in each namespace
for ns in $NAMESPACES; do
    echo "Processing namespace: $ns"
    echo "─────────────────────────────────────────────────────────"

    # Get all pods
    PODS=$(kubectl get pods -n "$ns" -o json 2>/dev/null | jq -r '.items[].metadata.name' || echo "")

    if [ -z "$PODS" ]; then
        echo "  No pods found in namespace $ns"
        continue
    fi

    for pod in $PODS; do
        POD_STATUS=$(kubectl get pod "$pod" -n "$ns" -o jsonpath='{.status.phase}' 2>/dev/null || echo "Unknown")
        POD_RESTART_POLICY=$(kubectl get pod "$pod" -n "$ns" -o jsonpath='{.spec.restartPolicy}' 2>/dev/null || echo "Always")

        echo "  Pod: $pod"
        echo "    Status: $POD_STATUS"
        echo "    Restart Policy: $POD_RESTART_POLICY"

        # Only restart if:
        # 1. Pod is not Running
        # 2. Restart policy is Always
        # 3. Pod is not being deleted
        if [ "$POD_STATUS" != "Running" ] && [ "$POD_RESTART_POLICY" = "Always" ]; then
            POD_DELETION=$(kubectl get pod "$pod" -n "$ns" -o jsonpath='{.metadata.deletionTimestamp}' 2>/dev/null || echo "")

            if [ -z "$POD_DELETION" ]; then
                echo "    🔄 Restarting pod..."
                kubectl delete pod "$pod" -n "$ns" --grace-period=30 || echo "    ❌ Failed to restart"
                echo "    ✅ Restart initiated (will recreate automatically)"
            else
                echo "    ⏳ Pod already being deleted, skipping"
            fi
        elif [ "$POD_STATUS" = "Running" ]; then
            echo "    ✅ Already running, skipping"
        else
            echo "    ⚠️  Restart policy is not 'Always', skipping"
        fi
        echo ""
    done

    echo ""
done

echo "════════════════════════════════════════════════════════════"
echo "Auto Pod Restart Complete: $(date '+%Y-%m-%d %H:%M:%S')"
echo "════════════════════════════════════════════════════════════"
echo ""

# Wait a bit and show final status
sleep 10
echo "Final pod status:"
for ns in $NAMESPACES; do
    echo "Namespace: $ns"
    kubectl get pods -n "$ns" 2>/dev/null || echo "  No pods"
    echo ""
done
