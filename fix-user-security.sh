#!/bin/bash
#
# Fix Security Issues for Existing Users
# Removes sudo access and creates ServiceAccount secrets
#

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root${NC}"
    exit 1
fi

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║            Fix User Security Issues                        ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Get list of users from /data
USERS=($(ls -1 /data 2>/dev/null | grep -v "lost+found" || echo ""))

if [ ${#USERS[@]} -eq 0 ] || [ -z "${USERS[0]}" ]; then
    echo -e "${YELLOW}No users found in /data${NC}"
    exit 0
fi

echo -e "${YELLOW}Found users: ${USERS[@]}${NC}"
echo ""

read -p "Fix security for all users? (y/N): " confirm
if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
    echo "Cancelled."
    exit 0
fi

echo ""

for USERNAME in "${USERS[@]}"; do
    # Check if Linux user exists
    if ! id "$USERNAME" &>/dev/null; then
        echo -e "${YELLOW}⚠️  Skipping $USERNAME (no Linux user)${NC}"
        continue
    fi

    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}Processing: $USERNAME${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    # Check current groups
    CURRENT_GROUPS=$(groups "$USERNAME")
    echo "Current groups: $CURRENT_GROUPS"

    # Fix 1: Remove sudo access
    if echo "$CURRENT_GROUPS" | grep -q "sudo"; then
        echo -e "${YELLOW}[1/3] Removing sudo access...${NC}"
        deluser "$USERNAME" sudo
        echo -e "${GREEN}✅ Sudo access removed${NC}"
    else
        echo -e "${GREEN}[1/3] User doesn't have sudo (OK)${NC}"
    fi

    # Fix 2: Check docker group (optional removal)
    if echo "$CURRENT_GROUPS" | grep -q "docker"; then
        echo -e "${YELLOW}[2/3] User has docker group access${NC}"
        echo "   Docker group allows bypassing Kubernetes limits"
        read -p "   Remove docker group for $USERNAME? (y/N): " remove_docker
        if [ "$remove_docker" = "y" ] || [ "$remove_docker" = "Y" ]; then
            deluser "$USERNAME" docker
            echo -e "${GREEN}✅ Docker access removed${NC}"
        else
            echo -e "${YELLOW}⚠️  Docker access kept (user can bypass limits)${NC}"
        fi
    else
        echo -e "${GREEN}[2/3] User doesn't have docker access (OK)${NC}"
    fi

    # Fix 3: Create ServiceAccount secret
    if kubectl get namespace "$USERNAME" &>/dev/null; then
        echo -e "${YELLOW}[3/3] Creating ServiceAccount secret...${NC}"

        # Check if secret already exists
        if kubectl get secret "${USERNAME}-token" -n "$USERNAME" &>/dev/null; then
            echo "   Secret already exists, recreating..."
            kubectl delete secret "${USERNAME}-token" -n "$USERNAME"
        fi

        # Create secret
        cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: ${USERNAME}-token
  namespace: ${USERNAME}
  annotations:
    kubernetes.io/service-account.name: ${USERNAME}
type: kubernetes.io/service-account-token
EOF

        echo -e "${GREEN}✅ ServiceAccount secret created${NC}"

        # Wait for token to be populated
        echo "   Waiting for token generation..."
        sleep 3

        # Get the token
        TOKEN=$(kubectl get secret "${USERNAME}-token" -n "$USERNAME" -o jsonpath='{.data.token}' 2>/dev/null | base64 -d)

        if [ -n "$TOKEN" ]; then
            echo -e "${GREEN}✅ Token generated${NC}"

            # Update credentials file
            CREDS_FILE="/root/users/${USERNAME}-credentials.txt"
            if [ -f "$CREDS_FILE" ]; then
                # Update token in file
                sed -i "/Token:/c\  Token: $TOKEN" "$CREDS_FILE"
                echo -e "${GREEN}✅ Credentials file updated${NC}"
            fi
        else
            echo -e "${RED}❌ Failed to generate token${NC}"
        fi
    else
        echo -e "${YELLOW}[3/3] No Kubernetes namespace found for $USERNAME${NC}"
    fi

    echo ""
done

echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              Security Fixes Complete                       ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

echo -e "${BLUE}Updated User Permissions:${NC}"
for USERNAME in "${USERS[@]}"; do
    if id "$USERNAME" &>/dev/null; then
        GROUPS=$(groups "$USERNAME" 2>/dev/null | cut -d: -f2)
        HAS_SUDO=$(echo "$GROUPS" | grep -q "sudo" && echo "❌ YES" || echo "✅ NO")
        HAS_DOCKER=$(echo "$GROUPS" | grep -q "docker" && echo "⚠️  YES" || echo "✅ NO")
        echo "  $USERNAME:"
        echo "    Sudo:   $HAS_SUDO"
        echo "    Docker: $HAS_DOCKER"
        echo "    Groups: $GROUPS"
    fi
done

echo ""
echo -e "${YELLOW}📝 Next Steps:${NC}"
echo ""
echo "1. Inform users about changes:"
echo "   - No sudo access anymore"
echo "   - Use Kubernetes Dashboard or kubectl for workloads"
echo "   - New tokens available (check credentials files)"
echo ""
echo "2. Future users will be created securely:"
echo "   - Update create-user script (already fixed)"
echo "   - No sudo by default"
echo "   - ServiceAccount secrets auto-created"
echo ""
echo "3. View user credentials:"
echo "   ls /root/users/"
echo "   cat /root/users/<username>-credentials.txt"
echo ""
