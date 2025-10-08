#!/bin/bash
#
# Reboot Safety Test
# Checks if system will come back up correctly after reboot
#

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║              REBOOT SAFETY CHECK                           ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

ISSUES=0

# Check 1: Service enablement
echo -e "${BLUE}[1/10] Checking critical services...${NC}"
SERVICES=(docker k3s cloudflared ssh)
for svc in "${SERVICES[@]}"; do
    if systemctl is-enabled "$svc" &>/dev/null; then
        echo -e "  ✅ $svc: enabled"
    else
        echo -e "  ${RED}❌ $svc: NOT enabled${NC}"
        ISSUES=$((ISSUES + 1))
    fi
done
echo ""

# Check 2: NVIDIA modules
echo -e "${BLUE}[2/10] Checking NVIDIA modules...${NC}"
if [ -f /etc/modules-load.d/nvidia.conf ]; then
    echo -e "  ✅ NVIDIA modules configured"
else
    echo -e "  ${YELLOW}⚠️  NVIDIA modules not in /etc/modules-load.d/${NC}"
    echo "     Modules load via DKMS but persistence not configured"
    ISSUES=$((ISSUES + 1))
fi
echo ""

# Check 3: fstab mounts
echo -e "${BLUE}[3/10] Checking fstab mounts...${NC}"
if grep -q "/data" /etc/fstab; then
    echo -e "  ✅ /data mount configured"
    SOURCE=$(grep "/data" /etc/fstab | awk '{print $1}')
    if [ -e "$SOURCE" ] || echo "$SOURCE" | grep -q "Volume"; then
        echo -e "  ✅ Source exists: $SOURCE"
    else
        echo -e "  ${RED}❌ Source missing: $SOURCE${NC}"
        ISSUES=$((ISSUES + 1))
    fi
else
    echo -e "  ${RED}❌ /data not in fstab${NC}"
    ISSUES=$((ISSUES + 1))
fi
echo ""

# Check 4: Cloudflare config
echo -e "${BLUE}[4/10] Checking Cloudflare tunnel config...${NC}"
if [ -f /etc/cloudflared/config.yml ]; then
    echo -e "  ✅ Tunnel config exists"
    if [ -f /etc/cloudflared/*.json ]; then
        echo -e "  ✅ Credentials exist"
    else
        echo -e "  ${RED}❌ Credentials missing${NC}"
        ISSUES=$((ISSUES + 1))
    fi
else
    echo -e "  ${RED}❌ Tunnel config missing${NC}"
    ISSUES=$((ISSUES + 1))
fi
echo ""

# Check 5: K3s config
echo -e "${BLUE}[5/10] Checking K3s configuration...${NC}"
if [ -f /etc/rancher/k3s/k3s.yaml ]; then
    echo -e "  ✅ K3s config exists"
else
    echo -e "  ${RED}❌ K3s config missing${NC}"
    ISSUES=$((ISSUES + 1))
fi
echo ""

# Check 6: Docker data
echo -e "${BLUE}[6/10] Checking Docker configuration...${NC}"
if [ -f /etc/docker/daemon.json ]; then
    echo -e "  ✅ Docker daemon config exists"
else
    echo -e "  ${YELLOW}⚠️  Docker daemon config missing${NC}"
fi
echo ""

# Check 7: User data
echo -e "${BLUE}[7/10] Checking user data directories...${NC}"
if [ -d /data ]; then
    USER_COUNT=$(ls -1 /data 2>/dev/null | grep -v "lost+found" | wc -l)
    echo -e "  ✅ /data exists with $USER_COUNT user(s)"
else
    echo -e "  ${YELLOW}⚠️  /data not mounted${NC}"
fi
echo ""

# Check 8: NVIDIA persistence
echo -e "${BLUE}[8/10] Checking NVIDIA persistence daemon...${NC}"
if systemctl is-active nvidia-persistenced &>/dev/null; then
    echo -e "  ✅ nvidia-persistenced running"
else
    echo -e "  ${YELLOW}⚠️  nvidia-persistenced not running${NC}"
fi
echo ""

# Check 9: Swap
echo -e "${BLUE}[9/10] Checking swap configuration...${NC}"
if grep -q swap /etc/fstab; then
    echo -e "  ✅ Swap configured"
else
    echo -e "  ${YELLOW}⚠️  No swap in fstab${NC}"
fi
echo ""

# Check 10: Disk space
echo -e "${BLUE}[10/10] Checking disk space...${NC}"
ROOT_USAGE=$(df / | tail -1 | awk '{print $5}' | sed 's/%//')
if [ "$ROOT_USAGE" -lt 80 ]; then
    echo -e "  ✅ Root disk: ${ROOT_USAGE}%"
else
    echo -e "  ${YELLOW}⚠️  Root disk high: ${ROOT_USAGE}%${NC}"
fi
echo ""

# Summary
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
if [ $ISSUES -eq 0 ]; then
    echo -e "${GREEN}✅ SYSTEM IS REBOOT-SAFE${NC}"
    echo ""
    echo "All critical services and configurations are in place."
    echo "System should come back up automatically after reboot."
else
    echo -e "${YELLOW}⚠️  FOUND $ISSUES ISSUE(S)${NC}"
    echo ""
    echo "Some issues detected. Review above and fix before rebooting."
fi
echo ""

exit $ISSUES
