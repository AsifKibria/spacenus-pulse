#!/bin/bash
#
# Install User Management Scripts
# Installs create-user and delete-user to /usr/local/bin
#

set -e

GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root${NC}"
    exit 1
fi

echo -e "${BLUE}Installing user management scripts...${NC}"
echo ""

# Get script directory
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Copy scripts
cp "$SCRIPT_DIR/create-user" /usr/local/bin/create-user
cp "$SCRIPT_DIR/delete-user" /usr/local/bin/delete-user
cp "$SCRIPT_DIR/list-users" /usr/local/bin/list-users
cp "$SCRIPT_DIR/edit-user" /usr/local/bin/edit-user
cp "$SCRIPT_DIR/generate-user-access-info.sh" /usr/local/bin/generate-user-access

# Make executable
chmod +x /usr/local/bin/create-user
chmod +x /usr/local/bin/delete-user
chmod +x /usr/local/bin/list-users
chmod +x /usr/local/bin/edit-user
chmod +x /usr/local/bin/generate-user-access

echo -e "${GREEN}✅ Scripts installed successfully${NC}"
echo ""
echo "Available commands:"
echo "  create-user           - Create new isolated user environment"
echo "  edit-user             - Modify user resource allocation"
echo "  list-users            - View all users with resource allocation and usage"
echo "  delete-user           - Delete user and all resources"
echo "  generate-user-access  - Generate personalized access guide for user"
echo ""
echo "Usage:"
echo "  sudo create-user <username> [options]"
echo "  sudo edit-user <username> [options]"
echo "  sudo list-users [--detailed]"
echo "  sudo delete-user <username> [--force]"
echo ""
echo "Examples:"
echo "  sudo create-user john"
echo "  sudo create-user jane --cpu 16 --memory 32 --gpu 2"
echo "  sudo edit-user john --cpu 16 --memory 32"
echo "  sudo edit-user jane --gpu 2"
echo "  sudo list-users"
echo "  sudo list-users --detailed"
echo "  sudo delete-user john"
echo ""
