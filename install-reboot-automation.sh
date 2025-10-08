#!/bin/bash
#
# Install Reboot Automation
# Sets up systemd services to run after every boot
#

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root${NC}"
    exit 1
fi

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║           Installing Reboot Automation                    ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Install scripts
echo -e "${BLUE}[1/5] Installing scripts...${NC}"
cp "$SCRIPT_DIR/post-reboot-check.sh" /usr/local/bin/post-reboot-check
cp "$SCRIPT_DIR/auto-restart-pods.sh" /usr/local/bin/auto-restart-pods
chmod +x /usr/local/bin/post-reboot-check
chmod +x /usr/local/bin/auto-restart-pods
echo -e "${GREEN}✅ Scripts installed${NC}"
echo ""

# Create systemd service for post-reboot check
echo -e "${BLUE}[2/5] Creating post-reboot-check service...${NC}"
cat > /etc/systemd/system/post-reboot-check.service <<EOF
[Unit]
Description=Post-Reboot System Verification
After=network-online.target k3s.service docker.service cloudflared.service
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/post-reboot-check
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
echo -e "${GREEN}✅ Service created${NC}"
echo ""

# Create systemd service for auto pod restart (optional)
echo -e "${BLUE}[3/5] Creating auto-restart-pods service...${NC}"
cat > /etc/systemd/system/auto-restart-pods.service <<EOF
[Unit]
Description=Auto Restart User Pods After Reboot
After=post-reboot-check.service
Wants=post-reboot-check.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/auto-restart-pods
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
echo -e "${GREEN}✅ Service created${NC}"
echo ""

# Enable services
echo -e "${BLUE}[4/5] Enabling services...${NC}"
systemctl daemon-reload
systemctl enable post-reboot-check.service
echo -e "${GREEN}✅ post-reboot-check enabled${NC}"
echo ""

# Ask about auto-restart
echo -e "${YELLOW}Do you want to enable automatic pod restart after reboot?${NC}"
echo "This will automatically restart user pods that are not running."
echo ""
read -p "Enable auto-restart-pods? (y/N): " enable_restart

if [ "$enable_restart" = "y" ] || [ "$enable_restart" = "Y" ]; then
    systemctl enable auto-restart-pods.service
    echo -e "${GREEN}✅ auto-restart-pods enabled${NC}"
    AUTO_RESTART_ENABLED="Yes"
else
    echo -e "${YELLOW}⚠️  auto-restart-pods NOT enabled${NC}"
    echo "You can enable it later with: sudo systemctl enable auto-restart-pods.service"
    AUTO_RESTART_ENABLED="No"
fi
echo ""

# Create pre-reboot script
echo -e "${BLUE}[5/5] Creating pre-reboot helper script...${NC}"
cat > /usr/local/bin/safe-reboot <<'EOF'
#!/bin/bash
#
# Safe Reboot - Runs checks before rebooting
#

set -e

SCRIPT_DIR="/home/spacenus/Documents/spacenus-pulse"

echo "Running pre-reboot checks..."
echo ""

if [ -f "$SCRIPT_DIR/reboot-test.sh" ]; then
    "$SCRIPT_DIR/reboot-test.sh"
    if [ $? -eq 0 ]; then
        echo ""
        echo "✅ System is reboot-safe"
        echo ""
        read -p "Proceed with reboot? (y/N): " confirm
        if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
            echo "Rebooting in 5 seconds..."
            sleep 5
            /usr/sbin/reboot
        else
            echo "Cancelled."
        fi
    else
        echo ""
        echo "⚠️  Issues found. Fix them before rebooting."
        echo ""
        read -p "Reboot anyway? (y/N): " force
        if [ "$force" = "y" ] || [ "$force" = "Y" ]; then
            echo "Rebooting in 5 seconds..."
            sleep 5
            /usr/sbin/reboot
        else
            echo "Cancelled."
        fi
    fi
else
    echo "Reboot test script not found. Rebooting anyway..."
    sleep 3
    /usr/sbin/reboot
fi
EOF
chmod +x /usr/local/bin/safe-reboot
echo -e "${GREEN}✅ safe-reboot command created${NC}"
echo ""

# Summary
echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              ✅ INSTALLATION COMPLETE                      ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}Installed Services:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  ✅ post-reboot-check    - Verifies system after boot"
echo "  $([ "$AUTO_RESTART_ENABLED" = "Yes" ] && echo "✅" || echo "⚠️ ") auto-restart-pods    - Restarts user pods: $AUTO_RESTART_ENABLED"
echo ""
echo -e "${BLUE}New Commands:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  safe-reboot           - Run checks then reboot"
echo "  sudo systemctl status post-reboot-check   - View last check"
echo "  sudo journalctl -u post-reboot-check      - View check logs"
echo ""
echo -e "${BLUE}What Happens on Reboot:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  1. System boots normally"
echo "  2. post-reboot-check runs automatically (logs to /var/log/post-reboot-check.log)"
echo "  3. $([ "$AUTO_RESTART_ENABLED" = "Yes" ] && echo "auto-restart-pods restarts user pods automatically" || echo "User pods require manual restart")"
echo "  4. Check status: sudo systemctl status post-reboot-check"
echo ""
echo -e "${YELLOW}Recommended:${NC}"
echo "  - Use 'safe-reboot' instead of 'sudo reboot'"
echo "  - Check /var/log/post-reboot-check.log after reboot"
echo ""

if [ "$AUTO_RESTART_ENABLED" = "No" ]; then
    echo -e "${YELLOW}Note: To enable auto-restart later:${NC}"
    echo "  sudo systemctl enable auto-restart-pods.service"
    echo ""
fi
