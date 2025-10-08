#!/bin/bash
set -e

MTU_VALUE=1300
PTERO_CONFIG="/etc/pterodactyl/config.yml"
PTERO_CONFIG_KEY="network_mtu"
PTERO_NETWORK_NAME="pterodactyl_nw"

info() {
    echo "[INFO] $1"
}

success() {
    echo "[SUCCESS] $1"
}

warning() {
    echo "[WARN] $1"
}

error() {
    echo "[ERROR] $1" >&2
    exit 1
}

if [ "$(id -u)" -ne 0 ]; then
   error "This script must be run as root. Try 'sudo ./script_name.sh'"
fi

clear
echo "======================================================"
echo "    Pterodactyl MTU Configuration Script (Final Version)"
echo "======================================================"
echo

info "Configuring MTU for Pterodactyl Wings in $PTERO_CONFIG..."
if [ ! -f "$PTERO_CONFIG" ]; then
    error "Pterodactyl configuration file $PTERO_CONFIG not found!"
fi

cp "$PTERO_CONFIG" "$PTERO_CONFIG.bak.$(date +%s)"
info "File $PTERO_CONFIG has been backed up."

if grep -qP "^\s*$PTERO_CONFIG_KEY:" "$PTERO_CONFIG"; then
    sed -i "s/^\(\s*$PTERO_CONFIG_KEY:\s*\).*/\1$MTU_VALUE/" "$PTERO_CONFIG"
    success "Existing '$PTERO_CONFIG_KEY' value in $PTERO_CONFIG has been changed to $MTU_VALUE."
else
    sed -i "/^\s*docker:/a \ \ $PTERO_CONFIG_KEY: $MTU_VALUE" "$PTERO_CONFIG"
    success "Line '$PTERO_CONFIG_KEY: $MTU_VALUE' has been added to $PTERO_CONFIG."
fi

info "Applying changes. This will temporarily stop Wings and all containers."

info "Stopping Pterodactyl Wings service..."
systemctl stop wings

if [ -n "$(docker ps -q)" ]; then
    info "Stopping all running Docker containers..."
    docker stop $(docker ps -q)
else
    info "No running Docker containers found."
fi

if docker network ls --format '{{.Name}}' | grep -q "^$PTERO_NETWORK_NAME$"; then
    info "Removing old Docker network '$PTERO_NETWORK_NAME'..."
    docker network rm "$PTERO_NETWORK_NAME"
else
    info "Docker network '$PTERO_NETWORK_NAME' not found (perhaps already removed)."
fi

info "Restarting Pterodactyl Wings service (will recreate the network)..."
systemctl start wings

echo
success "Pterodactyl network configuration has been applied!"
info "Checking current MTU status (waiting a few seconds for the interface to appear)..."
sleep 5

echo "------------------------------------------------------"
ip addr show pterodactyl0 | grep "mtu $MTU_VALUE" || echo "Interface pterodactyl0 not found or MTU has not changed."
echo "------------------------------------------------------"
warning "MAKE SURE the 'pterodactyl0' interface above shows 'mtu $MTU_VALUE'."
success "Process finished."
