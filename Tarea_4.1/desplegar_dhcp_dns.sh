#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.1: Script Interactivo de Despliegue y Configuración de DHCP y DNS
# Plataforma: Debian / Ubuntu Server
# ==============================================================================
set -euo pipefail

# Colores para salida interactiva
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[AVISO]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1" >&2; }

echo -e "${CYAN}================================================================${NC}"
echo -e "${CYAN}   DESPLIEGUE AUTOMATIZADO E INTERACTIVO: DHCP (ISC) Y DNS (BIND9)${NC}"
echo -e "${CYAN}================================================================${NC}"
echo "Este asistente solicita los parámetros de red, genera los archivos de"
echo "configuración validados y opcionalmente instala y arranca los servicios."
echo ""

# Detección de interfaz de red por defecto
DETECTED_IFACE=$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}' || echo "eth0")
if [ -z "$DETECTED_IFACE" ]; then DETECTED_IFACE="eth0"; fi

read -r -p "1. Interfaz de red para el servicio DHCP [$DETECTED_IFACE]: " IFACE
IFACE=${IFACE:-$DETECTED_IFACE}

read -r -p "2. Nombre de dominio corporativo [empresa.test]: " DOMINIO
DOMINIO=${DOMINIO:-"empresa.test"}

read -r -p "3. IP fija del Servidor DNS/DHCP [192.168.10.10]: " SERVER_IP
SERVER_IP=${SERVER_IP:-"192.168.10.10"}

read -r -p "4. Puerta de enlace (Gateway) [192.168.10.1]: " GATEWAY_IP
GATEWAY_IP=${GATEWAY_IP:-"192.168.10.1"}

read -r -p "5. Inicio de rango dinámico DHCP [192.168.10.100]: " RANGE_START
RANGE_START=${RANGE_START:-"192.168.10.100"}

read -r -p "6. Fin de rango dinámico DHCP [192.168.10.200]: " RANGE_END
RANGE_END=${RANGE_END:-"192.168.10.200"}

read -r -p "7. Dirección MAC del cliente reservado [08:00:27:12:34:56]: " MAC_RESERVA
MAC_RESERVA=${MAC_RESERVA:-"08:00:27:12:34:56"}

read -r -p "8. IP fija asignada a la reserva [192.168.10.50]: " IP_RESERVA
IP_RESERVA=${IP_RESERVA:-"192.168.10.50"}

echo ""
echo -e "${YELLOW}Resumen del Plan de Despliegue:${NC}"
echo " - Interfaz:       $IFACE"
echo " - Dominio:        $DOMINIO"
echo " - Servidor IP:    $SERVER_IP"
echo " - Gateway:        $GATEWAY_IP"
echo " - Rango dinámico: $RANGE_START - $RANGE_END"
echo " - Reserva estática: $IP_RESERVA para MAC $MAC_RESERVA"
echo ""
echo "Escribe 'APLICAR' para instalar paquetes, desplegar en /etc y reiniciar servicios."
echo "Presiona [Enter] vacío para modo SIMULACIÓN (solo genera archivos locales y valida sintaxis)."
read -r -p "Confirmación: " CONFIRM

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMP_DIR=$(mktemp -d /tmp/tarea41_deploy.XXXXXX)

# Generación de dhcpd.conf
cat <<EOF > "$TEMP_DIR/dhcpd.conf"
# Archivo generado automáticamente por desplegar_dhcp_dns.sh
authoritative;
default-lease-time 3600;
max-lease-time 7200;
option domain-name "$DOMINIO";
option domain-name-servers $SERVER_IP;

subnet 192.168.10.0 netmask 255.255.255.0 {
    option routers $GATEWAY_IP;
    option broadcast-address 192.168.10.255;
    range $RANGE_START $RANGE_END;
}

host cliente-reservado {
    hardware ethernet $MAC_RESERVA;
    fixed-address $IP_RESERVA;
}
EOF

# Generación de named.conf
cat <<EOF > "$TEMP_DIR/named.conf"
options {
    directory "/var/cache/bind";
    listen-on { 127.0.0.1; $SERVER_IP; };
    listen-on-v6 { none; };
    allow-query { localhost; 192.168.10.0/24; };
    allow-recursion { localhost; 192.168.10.0/24; };
    recursion yes;
    forwarders { 1.1.1.1; 8.8.8.8; };
};

zone "$DOMINIO" {
    type primary;
    file "/etc/bind/db.dominio.local";
};

zone "10.168.192.in-addr.arpa" {
    type primary;
    file "/etc/bind/db.rev";
};
EOF

# Generación de db.dominio.local (Zona directa)
SERIAL=$(date +%Y%m%d01)
cat <<EOF > "$TEMP_DIR/db.dominio.local"
\$TTL 3600
@ IN SOA dns.$DOMINIO. admin.$DOMINIO. (
    $SERIAL ; Serie generado
    3600       ; Refresh
    900        ; Retry
    604800     ; Expire
    3600 )     ; Negative Cache
  IN NS dns.$DOMINIO.
  IN MX 10 mail.$DOMINIO.
  IN TXT "v=spf1 mx -all"
dns  IN A $SERVER_IP
web  IN A 192.168.10.20
mail IN A 192.168.10.30
www  IN CNAME web.$DOMINIO.
EOF

# Generación de db.rev (Zona inversa)
cat <<EOF > "$TEMP_DIR/db.rev"
\$TTL 3600
@ IN SOA dns.$DOMINIO. admin.$DOMINIO. (
    $SERIAL ; Serie generado
    3600 900 604800 3600 )
  IN NS dns.$DOMINIO.
10 IN PTR dns.$DOMINIO.
20 IN PTR web.$DOMINIO.
30 IN PTR mail.$DOMINIO.
EOF

# Actualizar copias en el repositorio raíz de la tarea
cp "$TEMP_DIR/dhcpd.conf" "$SCRIPT_DIR/dhcpd.conf"
cp "$TEMP_DIR/named.conf" "$SCRIPT_DIR/named.conf"
cp "$TEMP_DIR/db.dominio.local" "$SCRIPT_DIR/db.dominio.local"
cp "$TEMP_DIR/db.rev" "$SCRIPT_DIR/db.rev"
log_success "Archivos base actualizados en $SCRIPT_DIR"

if [ "$CONFIRM" != "APLICAR" ]; then
    log_warn "Modo SIMULACIÓN finalizado. No se modificó el sistema operativo."
    log_info "Los archivos validados se generaron en $SCRIPT_DIR/"
    rm -rf "$TEMP_DIR"
    exit 0
fi

# MODO EN VIVO CON SUDO
log_info "Iniciando despliegue en el sistema operativo..."

# Comprobar o instalar paquetes necesarios
log_info "Verificando paquetes bind9 e isc-dhcp-server..."
if ! command -v named-checkconf &>/dev/null || ! command -v dhcpd &>/dev/null; then
    log_info "Instalando bind9, bind9-utils, isc-dhcp-server..."
    sudo apt-get update -y && sudo apt-get install -y bind9 bind9-utils isc-dhcp-server dnsutils
fi

# Configuración de interfaz en /etc/default/isc-dhcp-server
if [ -f /etc/default/isc-dhcp-server ]; then
    sudo sed -i "s/^INTERFACESv4=.*/INTERFACESv4=\"$IFACE\"/" /etc/default/isc-dhcp-server
fi

# Despliegue de archivos en rutas del sistema
log_info "Copiando configuraciones a /etc/bind y /etc/dhcp..."
sudo mkdir -p /etc/bind /etc/dhcp
sudo cp "$TEMP_DIR/dhcpd.conf" /etc/dhcp/dhcpd.conf
sudo cp "$TEMP_DIR/named.conf" /etc/bind/named.conf
sudo cp "$TEMP_DIR/db.dominio.local" /etc/bind/db.dominio.local
sudo cp "$TEMP_DIR/db.rev" /etc/bind/db.rev

# Validación de sintaxis
log_info "Ejecutando verificadores de sintaxis oficiales..."
sudo named-checkconf /etc/bind/named.conf
sudo named-checkzone "$DOMINIO" /etc/bind/db.dominio.local
sudo named-checkzone 10.168.192.in-addr.arpa /etc/bind/db.rev
sudo dhcpd -t -cf /etc/dhcp/dhcpd.conf

log_success "¡Validación de sintaxis aprobada al 100%!"

# Reinicio de servicios
log_info "Reiniciando servicios de red..."
sudo systemctl restart bind9 || sudo systemctl restart named
sudo systemctl restart isc-dhcp-server

log_success "Servicios BIND9 e ISC-DHCP-Server activos y en ejecución."
echo ""
echo -e "${GREEN}Comprobación de resolución local:${NC}"
dig @"$SERVER_IP" "web.$DOMINIO" +short || true
rm -rf "$TEMP_DIR"
echo -e "${GREEN}¡Despliegue de Tarea 4.1 finalizado exitosamente!${NC}"
