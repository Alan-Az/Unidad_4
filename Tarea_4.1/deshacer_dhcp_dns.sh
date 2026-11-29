#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.1: Script de Reversión y Limpieza (Rollback) de DHCP y DNS
# Plataforma: Debian / Ubuntu Server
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

echo -e "${CYAN}================================================================${NC}"
echo -e "${CYAN}   REVERSIÓN Y LIMPIEZA: SERVICIOS DHCP (ISC) Y DNS (BIND9)   ${NC}"
echo -e "${CYAN}================================================================${NC}"
echo "Este script detiene los servicios, elimina las zonas en /etc/bind,"
echo "limpia la configuración y leases de DHCP y deja el sistema limpio"
echo "para poder volver a ejecutar la prueba desde cero."
echo ""
echo "Escribe 'DESHACER' para proceder con la limpieza total del sistema."
echo "Presiona [Enter] vacío para cancelar."
read -r -p "Confirmación: " CONFIRM

if [ "$CONFIRM" != "DESHACER" ]; then
    log_warn "Operación cancelada. No se realizaron cambios en el sistema."
    exit 0
fi

log_info "1. Deteniendo y deshabilitando servicios isc-dhcp-server y bind9..."
sudo systemctl stop isc-dhcp-server 2>/dev/null || true
sudo systemctl disable isc-dhcp-server 2>/dev/null || true
sudo systemctl stop bind9 2>/dev/null || sudo systemctl stop named 2>/dev/null || true
sudo systemctl disable bind9 2>/dev/null || sudo systemctl disable named 2>/dev/null || true

log_info "2. Limpiando archivos de configuración de zonas DNS en /etc/bind/..."
sudo rm -f /etc/bind/db.dominio.local /etc/bind/db.rev
# Si named.conf contiene la declaración de la zona empresa.test, restaurar named.conf predeterminado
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

log_success "¡Limpieza de Tarea 4.1 finalizada!"
echo "El sistema ha regresado a su estado previo sin configuraciones activas."
echo "Podes volver a ejecutar './desplegar_dhcp_dns.sh' cuando desees."
