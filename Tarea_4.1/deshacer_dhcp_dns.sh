#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.1: Script Dinámico de Reversión y Limpieza (Rollback) de DHCP y DNS
# Lee el estado guardado por desplegar_dhcp_dns.sh o detecta recursos del host
# ==============================================================================
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[AVISO]${NC} $1"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_FILE="$SCRIPT_DIR/.deploy_state.env"

echo -e "${CYAN}================================================================${NC}"
echo -e "${CYAN}   REVERSIÓN Y LIMPIEZA DINÁMICA: SERVICIOS DHCP Y DNS        ${NC}"
echo -e "${CYAN}================================================================${NC}"

# Cargar estado si existe
if [ -f "$STATE_FILE" ]; then
    log_info "Recibiendo metadatos del despliegue anterior desde $STATE_FILE:"
    # shellcheck disable=SC1090
    source "$STATE_FILE"
    echo " - Interfaz:       ${DEPLOY_IFACE:-Desconocida}"
    echo " - IP del servidor:${DEPLOY_SERVER_IP:-Desconocida}"
    echo " - IP agregada:    $([ "${DEPLOY_IP_ADDED:-0}" = "1" ] && echo "Sí (alias temporal)" || echo "No (era IP nativa)")"
    echo " - Fecha:          ${DEPLOY_DATE:-Desconocida}"
else
    log_warn "No se encontró archivo de estado previo. Se procederá con limpieza estándar."
    DEPLOY_IFACE=""
    DEPLOY_SERVER_IP="192.168.10.10"
    DEPLOY_IP_ADDED="1"
fi

echo ""
echo "Escribe 'DESHACER' para proceder con la limpieza total del sistema."
echo "Presiona [Enter] vacío para cancelar."
read -r -p "Confirmación: " CONFIRM

if [ "$CONFIRM" != "DESHACER" ]; then
    log_warn "Operación cancelada. No se realizaron cambios en el sistema."
    exit 0
fi

log_info "1. Deteniendo y deshabilitando servicios isc-dhcp-server y bind9/named..."
sudo systemctl stop isc-dhcp-server 2>/dev/null || true
sudo systemctl disable isc-dhcp-server 2>/dev/null || true
sudo systemctl stop bind9 2>/dev/null || sudo systemctl stop named 2>/dev/null || true
sudo systemctl disable bind9 2>/dev/null || sudo systemctl disable named 2>/dev/null || true

log_info "2. Limpiando archivos de configuración de zonas DNS en /etc/bind/..."
sudo rm -f /etc/bind/db.dominio.local /etc/bind/db.rev
if [ -f /etc/bind/named.conf.default-zones ]; then
    sudo rm -f /etc/bind/named.conf
    echo 'include "/etc/bind/named.conf.options";' | sudo tee /etc/bind/named.conf >/dev/null
    echo 'include "/etc/bind/named.conf.local";' | sudo tee -a /etc/bind/named.conf >/dev/null
    echo 'include "/etc/bind/named.conf.default-zones";' | sudo tee -a /etc/bind/named.conf >/dev/null
fi

log_info "3. Limpiando configuración y base de leases de DHCP..."
sudo rm -f /etc/dhcp/dhcpd.conf
if [ -f /var/lib/dhcp/dhcpd.leases ]; then
    sudo truncate -s 0 /var/lib/dhcp/dhcpd.leases
fi
if [ -f /etc/default/isc-dhcp-server ]; then
    sudo sed -i 's/^INTERFACESv4=.*/INTERFACESv4=""/' /etc/default/isc-dhcp-server
fi

log_info "4. Removiendo alias de IP estática si fue asignada por el instalador..."
if [ "${DEPLOY_IP_ADDED:-1}" = "1" ] && [ -n "${DEPLOY_SERVER_IP:-}" ]; then
    if [ -n "${DEPLOY_IFACE:-}" ]; then
        sudo ip addr del "$DEPLOY_SERVER_IP/24" dev "$DEPLOY_IFACE" 2>/dev/null || true
        log_success "Alias $DEPLOY_SERVER_IP removido de $DEPLOY_IFACE"
    else
        for DEV in $(ip -o link show 2>/dev/null | awk -F': ' '$2 !~ "^lo$" {print $2}'); do
            sudo ip addr del "$DEPLOY_SERVER_IP/24" dev "$DEV" 2>/dev/null || true
        done
    fi
fi

# Eliminar archivo de estado
rm -f "$STATE_FILE"

log_success "¡Limpieza de Tarea 4.1 finalizada en este equipo!"
echo "Podes volver a ejecutar './desplegar_dhcp_dns.sh' cuando desees."
