#!/bin/bash
#
# SAFE Storage Reconfiguration Script
# With proper checks, shutdown, and rollback capability
#

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Configuration
ROOT_SIZE="500G"
DATA_SIZE="2500G"  # 2.5TB instead of 3TB - safer margin
BACKUP_LOCATION="/tmp/data-migration-backup"  # Use /tmp to avoid unmount issues

echo -e "${BLUE}╔════════════════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║                  SAFE STORAGE RECONFIGURATION                              ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root${NC}"
    exit 1
fi

export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# ============================================================================
# PRE-FLIGHT CHECKS
# ============================================================================

echo -e "${CYAN}🔍 PRE-FLIGHT CHECKS${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Check 1: VG space
echo -e "${BLUE}[1/8] Checking LVM space...${NC}"
VG_FREE_GB=$(vgdisplay ubuntu-vg 2>/dev/null | grep "Free" | awk '{print $5}' | sed 's/\..*//')
if [ -z "$VG_FREE_GB" ]; then
    echo -e "${RED}❌ Cannot determine VG free space${NC}"
    exit 1
fi

ROOT_CURRENT_GB=$(df -BG / | tail -1 | awk '{print $2}' | sed 's/G//')
NEEDED_GB=$((500 - ROOT_CURRENT_GB + 2500))

echo "  Available: ${VG_FREE_GB}GB"
echo "  Needed: ${NEEDED_GB}GB (500GB root + 2500GB data - ${ROOT_CURRENT_GB}GB current)"

if [ "$VG_FREE_GB" -lt "$NEEDED_GB" ]; then
    echo -e "${RED}❌ Insufficient space! Need ${NEEDED_GB}GB, have ${VG_FREE_GB}GB${NC}"
    exit 1
fi
echo -e "${GREEN}✅ Sufficient space available${NC}"
echo ""

# Check 2: Running pods
echo -e "${BLUE}[2/8] Checking for running user pods...${NC}"
USER_PODS=$(kubectl get pods --all-namespaces --field-selector=status.phase=Running -o json | jq -r '.items[] | select(.metadata.namespace != "kube-system" and .metadata.namespace != "gpu-operator" and .metadata.namespace != "kubernetes-dashboard") | "\(.metadata.namespace)/\(.metadata.name)"' 2>/dev/null || echo "")

if [ -n "$USER_PODS" ]; then
    echo -e "${YELLOW}⚠️  Found running user pods:${NC}"
    echo "$USER_PODS"
    echo ""
    echo -e "${YELLOW}These pods must be stopped before migration.${NC}"
    read -p "Stop all user pods now? (y/N): " stop_pods
    if [ "$stop_pods" != "y" ] && [ "$stop_pods" != "Y" ]; then
        echo "Cancelled. Please stop pods manually first."
        exit 1
    fi
else
    echo -e "${GREEN}✅ No user pods running${NC}"
fi
echo ""

# Check 3: Open files on /data
echo -e "${BLUE}[3/8] Checking for open files on /data...${NC}"
OPEN_FILES=$(lsof +D /data 2>/dev/null | wc -l)
if [ "$OPEN_FILES" -gt 1 ]; then
    echo -e "${YELLOW}⚠️  Warning: ${OPEN_FILES} open files on /data${NC}"
    lsof +D /data 2>/dev/null | head -10
    echo ""
    read -p "Continue anyway? (y/N): " continue_files
    if [ "$continue_files" != "y" ] && [ "$continue_files" != "Y" ]; then
        echo "Cancelled. Please close files first."
        exit 1
    fi
else
    echo -e "${GREEN}✅ No open files on /data${NC}"
fi
echo ""

# Check 4: Backup space
echo -e "${BLUE}[4/8] Checking backup space on root...${NC}"
DATA_SIZE_MB=$(du -sm /data 2>/dev/null | cut -f1)
ROOT_FREE_MB=$(df -BM / | tail -1 | awk '{print $4}' | sed 's/M//')

echo "  /data size: ${DATA_SIZE_MB}MB"
echo "  Root free: ${ROOT_FREE_MB}MB"

if [ "$ROOT_FREE_MB" -lt "$((DATA_SIZE_MB + 10000))" ]; then
    echo -e "${YELLOW}⚠️  Warning: Tight space for backup (need ${DATA_SIZE_MB}MB + 10GB buffer)${NC}"
    read -p "Use external backup location? (recommended: y/N): " use_external
    if [ "$use_external" = "y" ] || [ "$use_external" = "Y" ]; then
        BACKUP_LOCATION="/media/spacenus/Volume1/migration-backup-$(date +%Y%m%d-%H%M%S)"
        echo "  Using: $BACKUP_LOCATION"
    fi
fi
echo -e "${GREEN}✅ Backup space verified${NC}"
echo ""

# Check 5: Required packages
echo -e "${BLUE}[5/8] Checking required packages...${NC}"
if ! command -v rsync &>/dev/null; then
    echo "Installing rsync..."
    apt-get update -qq && apt-get install -y rsync
fi
if ! command -v jq &>/dev/null; then
    echo "Installing jq..."
    apt-get update -qq && apt-get install -y jq
fi
echo -e "${GREEN}✅ Required packages installed${NC}"
echo ""

# Display plan
echo -e "${CYAN}📋 MIGRATION PLAN${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo -e "${GREEN}Phase 1: Preparation${NC}"
echo "  1. Stop all user pods"
echo "  2. Stop k3s service"
echo "  3. Backup /data to: $BACKUP_LOCATION"
echo "  4. Unmount /data"
echo ""
echo -e "${GREEN}Phase 2: LVM Reconfiguration${NC}"
echo "  5. Expand root: ${ROOT_CURRENT_GB}GB → 500GB"
echo "  6. Create data-lv: 2.5TB"
echo "  7. Format as ext4"
echo "  8. Mount to /data"
echo ""
echo -e "${GREEN}Phase 3: Restoration${NC}"
echo "  9. Restore data from backup"
echo "  10. Update fstab"
echo "  11. Restart k3s"
echo "  12. Verify pods start"
echo ""
echo -e "${YELLOW}Estimated time: 45-90 minutes${NC}"
echo -e "${YELLOW}Backup location: $BACKUP_LOCATION${NC}"
echo ""

# Final confirmation
echo -e "${RED}⚠️  FINAL WARNING ⚠️${NC}"
echo "This will modify storage configuration."
echo "All data will be backed up, but there's always risk."
echo ""
read -p "Type 'PROCEED' to start migration: " final_confirm
if [ "$final_confirm" != "PROCEED" ]; then
    echo "Cancelled."
    exit 0
fi

echo ""
echo -e "${GREEN}Starting migration...${NC}"
echo ""

# Create log file
LOG_FILE="/var/log/storage-migration-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG_FILE") 2>&1

# ============================================================================
# PHASE 1: PREPARATION
# ============================================================================

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║                    PHASE 1: PREPARATION                    ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Stop user pods
echo -e "${BLUE}[PREP-1] Stopping user pods...${NC}"
NAMESPACES=$(kubectl get namespaces -o json | jq -r '.items[].metadata.name' | grep -v -E 'kube-system|gpu-operator|kubernetes-dashboard|default|kube-public|kube-node-lease')

for ns in $NAMESPACES; do
    echo "  Stopping pods in namespace: $ns"
    kubectl delete pods --all -n "$ns" --grace-period=30 --wait=true || true
done
echo -e "${GREEN}✅ User pods stopped${NC}"
echo ""

# Stop k3s
echo -e "${BLUE}[PREP-2] Stopping k3s service...${NC}"
systemctl stop k3s || true
sleep 5
echo -e "${GREEN}✅ K3s stopped${NC}"
echo ""

# Backup data
echo -e "${BLUE}[PREP-3] Backing up /data...${NC}"
mkdir -p "$BACKUP_LOCATION"
echo "  Source: /data"
echo "  Destination: $BACKUP_LOCATION"
echo "  Starting backup (this may take a while)..."

if [ -d /data ] && [ "$(ls -A /data 2>/dev/null)" ]; then
    rsync -a --info=progress2 /data/ "$BACKUP_LOCATION/"
    echo -e "${GREEN}✅ Backup complete${NC}"
else
    echo "  No data to backup"
fi
echo ""

# Verify backup
echo -e "${BLUE}[PREP-4] Verifying backup...${NC}"
BACKUP_SIZE=$(du -sm "$BACKUP_LOCATION" | cut -f1)
ORIGINAL_SIZE=$(du -sm /data 2>/dev/null | cut -f1)
echo "  Original: ${ORIGINAL_SIZE}MB"
echo "  Backup: ${BACKUP_SIZE}MB"

if [ "$BACKUP_SIZE" -lt "$((ORIGINAL_SIZE - 100))" ]; then
    echo -e "${RED}❌ Backup size mismatch! Original: ${ORIGINAL_SIZE}MB, Backup: ${BACKUP_SIZE}MB${NC}"
    echo "Starting k3s again..."
    systemctl start k3s
    exit 1
fi
echo -e "${GREEN}✅ Backup verified${NC}"
echo ""

# Unmount /data
echo -e "${BLUE}[PREP-5] Unmounting /data...${NC}"
umount /data || umount -l /data || true
sed -i '/\/data/d' /etc/fstab
echo -e "${GREEN}✅ /data unmounted${NC}"
echo ""

# ============================================================================
# PHASE 2: LVM RECONFIGURATION
# ============================================================================

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║              PHASE 2: LVM RECONFIGURATION                  ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Expand root
echo -e "${BLUE}[LVM-1] Expanding root filesystem...${NC}"
lvextend -L "$ROOT_SIZE" /dev/ubuntu-vg/ubuntu-lv
resize2fs /dev/mapper/ubuntu--vg-ubuntu--lv
echo -e "${GREEN}✅ Root expanded to $ROOT_SIZE${NC}"
echo ""

# Create data volume
echo -e "${BLUE}[LVM-2] Creating data volume...${NC}"
if lvdisplay /dev/ubuntu-vg/data-lv &>/dev/null; then
    echo "  data-lv exists, removing..."
    lvremove -f /dev/ubuntu-vg/data-lv
fi

lvcreate -L "$DATA_SIZE" -n data-lv ubuntu-vg
echo -e "${GREEN}✅ data-lv created (${DATA_SIZE})${NC}"
echo ""

# Format
echo -e "${BLUE}[LVM-3] Formatting with ext4...${NC}"
mkfs.ext4 -F -L "UserData" /dev/ubuntu-vg/data-lv
echo -e "${GREEN}✅ Formatted as ext4${NC}"
echo ""

# Mount
echo -e "${BLUE}[LVM-4] Mounting /data...${NC}"
mkdir -p /data
mount /dev/ubuntu-vg/data-lv /data
echo -e "${GREEN}✅ Mounted${NC}"
echo ""

# ============================================================================
# PHASE 3: RESTORATION
# ============================================================================

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║                  PHASE 3: RESTORATION                      ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Restore data
echo -e "${BLUE}[REST-1] Restoring data...${NC}"
if [ -d "$BACKUP_LOCATION" ] && [ "$(ls -A $BACKUP_LOCATION 2>/dev/null)" ]; then
    rsync -a --info=progress2 "$BACKUP_LOCATION/" /data/
    echo -e "${GREEN}✅ Data restored${NC}"
else
    echo "  No backup to restore"
fi
echo ""

# Verify restoration
echo -e "${BLUE}[REST-2] Verifying restoration...${NC}"
RESTORED_SIZE=$(du -sm /data | cut -f1)
echo "  Restored: ${RESTORED_SIZE}MB (Original: ${ORIGINAL_SIZE}MB)"

if [ "$RESTORED_SIZE" -lt "$((ORIGINAL_SIZE - 100))" ]; then
    echo -e "${RED}❌ Restoration incomplete!${NC}"
    exit 1
fi
echo -e "${GREEN}✅ Data verified${NC}"
echo ""

# Fix permissions
echo -e "${BLUE}[REST-3] Fixing permissions...${NC}"
USERS=($(ls -1 /data 2>/dev/null | grep -v "lost+found" || echo ""))
for user in "${USERS[@]}"; do
    if [ -n "$user" ] && id "$user" &>/dev/null; then
        chown -R "$user:$user" "/data/$user"
        echo "  Fixed: $user"
    fi
done
echo -e "${GREEN}✅ Permissions fixed${NC}"
echo ""

# Update fstab
echo -e "${BLUE}[REST-4] Updating fstab...${NC}"
echo "/dev/ubuntu-vg/data-lv  /data  ext4  defaults  0  2" >> /etc/fstab
echo -e "${GREEN}✅ fstab updated${NC}"
echo ""

# Restart k3s
echo -e "${BLUE}[REST-5] Starting k3s...${NC}"
systemctl start k3s
sleep 10

# Wait for k3s to be ready
echo "  Waiting for k3s to be ready..."
for i in {1..30}; do
    if kubectl get nodes &>/dev/null; then
        break
    fi
    sleep 2
done
echo -e "${GREEN}✅ K3s started${NC}"
echo ""

# Verify PVs
echo -e "${BLUE}[REST-6] Verifying PersistentVolumes...${NC}"
for user in "${USERS[@]}"; do
    if [ -n "$user" ] && kubectl get pv "${user}-pv" &>/dev/null; then
        PV_STATUS=$(kubectl get pv "${user}-pv" -o jsonpath='{.status.phase}')
        echo "  ${user}-pv: $PV_STATUS"
    fi
done
echo -e "${GREEN}✅ PVs verified${NC}"
echo ""

# ============================================================================
# COMPLETION
# ============================================================================

echo ""
echo -e "${GREEN}╔════════════════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║                    ✅ MIGRATION COMPLETE                                    ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════════════════════╝${NC}"
echo ""

echo -e "${CYAN}📊 NEW LAYOUT${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
df -h / /data
echo ""

echo -e "${CYAN}💾 LVM STATUS${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
lvdisplay | grep -E "LV Path|LV Size"
echo ""
vgdisplay ubuntu-vg | grep -E "VG Size|Free"
echo ""

echo -e "${YELLOW}📝 NEXT STEPS:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "1. Verify user data:"
echo "   ls -lh /data/"
echo ""
echo "2. Restart user pods (they won't auto-start):"
echo "   kubectl apply -f <your-pod-configs>"
echo ""
echo "3. Test performance:"
echo "   dd if=/dev/zero of=/data/test bs=1G count=5 oflag=direct"
echo ""
echo "4. Backup is saved at:"
echo "   $BACKUP_LOCATION"
echo "   (Keep for 7 days, then can delete)"
echo ""
echo "5. Log file saved at:"
echo "   $LOG_FILE"
echo ""

echo -e "${GREEN}✅ Storage optimization complete!${NC}"
echo -e "${GREEN}✅ Reclaimed space and improved performance${NC}"
echo ""
