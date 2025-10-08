#!/bin/bash
#
# Install Portainer - Better Kubernetes UI
# Provides visual pod creation and management
#

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║              Installing Portainer                          ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Create namespace
echo -e "${BLUE}[1/5] Creating portainer namespace...${NC}"
kubectl create namespace portainer 2>/dev/null || echo "Namespace exists"
echo -e "${GREEN}✅ Namespace ready${NC}"
echo ""

# Install Portainer
echo -e "${BLUE}[2/5] Installing Portainer...${NC}"
kubectl apply -n portainer -f https://downloads.portainer.io/ce2-19/portainer.yaml
echo -e "${GREEN}✅ Portainer deployed${NC}"
echo ""

# Wait for deployment
echo -e "${BLUE}[3/5] Waiting for Portainer to be ready...${NC}"
kubectl wait --for=condition=available --timeout=120s deployment/portainer -n portainer
echo -e "${GREEN}✅ Portainer is running${NC}"
echo ""

# Get service details
echo -e "${BLUE}[4/5] Getting service information...${NC}"
PORTAINER_PORT=$(kubectl get svc portainer -n portainer -o jsonpath='{.spec.ports[0].nodePort}')
PORTAINER_IP=$(kubectl get svc portainer -n portainer -o jsonpath='{.spec.clusterIP}')
echo "  Service IP: $PORTAINER_IP"
echo "  NodePort: $PORTAINER_PORT"
echo -e "${GREEN}✅ Service details retrieved${NC}"
echo ""

# Update Cloudflare tunnel config
echo -e "${BLUE}[5/5] Updating Cloudflare tunnel config...${NC}"
cat <<EOF

To add Portainer to your Cloudflare tunnel, add this to /etc/cloudflared/config.yml:

  # Portainer
  - hostname: portainer.ana.farm
    service: https://${PORTAINER_IP}:9443
    originRequest:
      noTLSVerify: true

Then:
1. Update DNS in Cloudflare dashboard: portainer.ana.farm → Tunnel
2. Restart cloudflared: sudo systemctl restart cloudflared
EOF
echo ""

echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              ✅ Portainer Installed                         ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

echo -e "${YELLOW}📋 Next Steps:${NC}"
echo ""
echo "1. Add to Cloudflare tunnel (see above)"
echo ""
echo "2. Access locally (for testing):"
echo "   https://localhost:$PORTAINER_PORT"
echo "   Or: https://10.100.200.50:$PORTAINER_PORT"
echo ""
echo "3. After Cloudflare setup:"
echo "   https://portainer.ana.farm"
echo ""
echo "4. First login:"
echo "   - Create admin password"
echo "   - Select 'Kubernetes via kubeconfig'"
echo "   - Already connected to local cluster"
echo ""
echo "5. Features available:"
echo "   - Visual pod creation"
echo "   - Template library"
echo "   - Resource management"
echo "   - User access control"
echo ""
echo -e "${BLUE}Documentation:${NC} https://docs.portainer.io/"
echo ""
