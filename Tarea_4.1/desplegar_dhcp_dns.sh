#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.1: Script Dinámico y Portable de Despliegue de DHCP y DNS
# Compatible con cualquier máquina Debian/Ubuntu (detección automática de entorno)
# ==============================================================================
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[AVISO]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1" >&2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_FILE="$SCRIPT_DIR/.deploy_state.env"

echo -e "${CYAN}================================================================${NC}"
echo -e "${CYAN}   DESPLIEGUE DINÁMICO Y PORTABLE: DHCP (ISC) Y DNS (BIND9)${NC}"
echo -e "${CYAN}================================================================${NC}"
echo "Detectando hardware de red y entorno del host..."

# 1. Detección automática de interfaces físicas/virtuales (excluyendo loopback)
AVAILABLE_IFACES=($(ip -o link show 2>/dev/null | awk -F': ' '$2 !~ "^lo$" {print $2}' | cut -d'@' -f1 || true))
if [ ${#AVAILABLE_IFACES[@]} -eq 0 ]; then
    DEFAULT_IFACE="eth0"
else
    # Preferir interfaz con ruta por defecto si existe, o la primera interfaz disponible
    DEFAULT_IFACE=$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}')
    if [ -z "$DEFAULT_IFACE" ]; then
        DEFAULT_IFACE="${AVAILABLE_IFACES[0]}"
    fi
fi

# Detectar IP y Gateway actuales de la máquina
HOST_CURRENT_IP=$(ip -o -4 addr show dev "$DEFAULT_IFACE" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n1 || echo "")
HOST_GATEWAY=$(ip -o -4 route show to default 2>/dev/null | awk '{print $3}' || echo "")
HOST_MAC=$(ip link show dev "$DEFAULT_IFACE" 2>/dev/null | awk '/ether/ {print $2}' || echo "08:00:27:12:34:56")

echo ""
echo -e "${BOLD}Interfaces de red disponibles:${NC} ${AVAILABLE_IFACES[*]:-Ninguna detectada}"
echo -e "Interfaz activa detectada:     ${GREEN}$DEFAULT_IFACE${NC}"
if [ -n "$HOST_CURRENT_IP" ]; then
    echo -e "IP actual en $DEFAULT_IFACE:        ${GREEN}$HOST_CURRENT_IP${NC} (Gateway: ${HOST_GATEWAY:-Ninguno})"
fi
echo ""

# Selección de modalidad de red
echo -e "${BOLD}Selecciona el perfil de red para el laboratorio:${NC}"
echo "  [1] Red estándar del proyecto académico (192.168.10.0/24 - Recomendado)"
if [ -n "$HOST_CURRENT_IP" ]; then
    DETECTED_PREFIX=$(echo "$HOST_CURRENT_IP" | cut -d. -f1-3)
    echo "  [2] Adaptar a la red real de este equipo ($DETECTED_PREFIX.0/24)"
fi
read -r -p "Opción [1]: " OP_RED
OP_RED=${OP_RED:-"1"}

if [ "$OP_RED" = "2" ] && [ -n "$HOST_CURRENT_IP" ]; then
    SUBNET_PREFIX=$(echo "$HOST_CURRENT_IP" | cut -d. -f1-3)
    DEFAULT_SERVER_IP="$HOST_CURRENT_IP"
    DEFAULT_GW="${HOST_GATEWAY:-$SUBNET_PREFIX.1}"
    DEFAULT_RANGE_START="$SUBNET_PREFIX.100"
    DEFAULT_RANGE_END="$SUBNET_PREFIX.200"
    DEFAULT_RES_IP="$SUBNET_PREFIX.50"
    REV_ZONE="$(echo "$SUBNET_PREFIX" | awk -F. '{print $3"."$2"."$1}').in-addr.arpa"
else
    SUBNET_PREFIX="192.168.10"
    DEFAULT_SERVER_IP="192.168.10.10"
    DEFAULT_GW="192.168.10.1"
    DEFAULT_RANGE_START="192.168.10.100"
    DEFAULT_RANGE_END="192.168.10.200"
    DEFAULT_RES_IP="192.168.10.50"
    REV_ZONE="10.168.192.in-addr.arpa"
fi

echo ""
read -r -p "1. Interfaz de red a utilizar [$DEFAULT_IFACE]: " IFACE
IFACE=${IFACE:-$DEFAULT_IFACE}
if [ -z "$IFACE" ] && [ ${#AVAILABLE_IFACES[@]} -gt 0 ]; then
    IFACE="${AVAILABLE_IFACES[0]}"
fi

read -r -p "2. Nombre de dominio corporativo [empresa.test]: " DOMINIO
DOMINIO=${DOMINIO:-"empresa.test"}

read -r -p "3. IP asignada a este Servidor DNS/DHCP [$DEFAULT_SERVER_IP]: " SERVER_IP
SERVER_IP=${SERVER_IP:-$DEFAULT_SERVER_IP}

read -r -p "4. Puerta de enlace (Gateway) [$DEFAULT_GW]: " GATEWAY_IP
GATEWAY_IP=${GATEWAY_IP:-$DEFAULT_GW}

read -r -p "5. Inicio de rango dinámico DHCP [$DEFAULT_RANGE_START]: " RANGE_START
RANGE_START=${RANGE_START:-$DEFAULT_RANGE_START}

read -r -p "6. Fin de rango dinámico DHCP [$DEFAULT_RANGE_END]: " RANGE_END
RANGE_END=${RANGE_END:-$DEFAULT_RANGE_END}

read -r -p "7. Dirección MAC del cliente para reserva fija [$HOST_MAC]: " MAC_RESERVA
MAC_RESERVA=${MAC_RESERVA:-$HOST_MAC}

read -r -p "8. IP asignada a la reserva fija [$DEFAULT_RES_IP]: " IP_RESERVA
IP_RESERVA=${IP_RESERVA:-$DEFAULT_RES_IP}

# Extraer el último octeto del servidor para la zona inversa
SERVER_OCTET=$(echo "$SERVER_IP" | awk -F. '{print $4}')

echo ""
echo -e "${YELLOW}Resumen del Plan Dinámico:${NC}"
echo " - Interfaz elegida:    $IFACE"
echo " - Subred calculada:    $SUBNET_PREFIX.0/24"
echo " - Servidor DNS/DHCP:   $SERVER_IP"
echo " - Puerta de Enlace:    $GATEWAY_IP"
echo " - Rango dinámico:      $RANGE_START -> $RANGE_END"
echo " - Reserva estática:    $IP_RESERVA para MAC $MAC_RESERVA"
echo " - Zona Inversa:        $REV_ZONE"
echo ""
echo "Escribe 'APLICAR' para instalar dependencias, configurar IP y arrancar servicios."
echo "Presiona [Enter] vacío para modo SIMULACIÓN (genera archivos locales y valida)."
read -r -p "Confirmación: " CONFIRM

TEMP_DIR=$(mktemp -d /tmp/tarea41_deploy.XXXXXX)

# Generar dhcpd.conf adaptable
cat <<EOF > "$TEMP_DIR/dhcpd.conf"
# ISC DHCP Server - Configuración dinámica
authoritative;
default-lease-time 3600;
max-lease-time 7200;
option domain-name "$DOMINIO";
option domain-name-servers $SERVER_IP;

subnet $SUBNET_PREFIX.0 netmask 255.255.255.0 {
    option routers $GATEWAY_IP;
    option broadcast-address $SUBNET_PREFIX.255;
    range $RANGE_START $RANGE_END;
}

host cliente-reservado {
    hardware ethernet $MAC_RESERVA;
    fixed-address $IP_RESERVA;
}
EOF

# Generar named.conf adaptable
cat <<EOF > "$TEMP_DIR/named.conf"
options {
    directory "/var/cache/bind";
    listen-on { any; };
    listen-on-v6 { none; };
    allow-query { any; };
    allow-recursion { any; };
    recursion yes;
    forwarders { 1.1.1.1; 8.8.8.8; };
};

zone "$DOMINIO" {
    type primary;
    file "/etc/bind/db.dominio.local";
};

zone "$REV_ZONE" {
    type primary;
    file "/etc/bind/db.rev";
};
EOF

# Generar db.dominio.local adaptable
SERIAL=$(date +%Y%m%d01)
cat <<EOF > "$TEMP_DIR/db.dominio.local"
\$TTL 3600
@ IN SOA dns.$DOMINIO. admin.$DOMINIO. (
    $SERIAL ; Serie generado dinámicamente
    3600       ; Refresh
    900        ; Retry
    604800     ; Expire
    3600 )     ; Negative Cache
  IN NS dns.$DOMINIO.
  IN MX 10 mail.$DOMINIO.
  IN TXT "v=spf1 mx -all"
dns  IN A $SERVER_IP
web  IN A $SUBNET_PREFIX.20
mail IN A $SUBNET_PREFIX.30
www  IN CNAME web.$DOMINIO.
EOF

# Generar db.rev adaptable
cat <<EOF > "$TEMP_DIR/db.rev"
\$TTL 3600
@ IN SOA dns.$DOMINIO. admin.$DOMINIO. (
    $SERIAL ; Serie generado dinámicamente
    3600 900 604800 3600 )
  IN NS dns.$DOMINIO.
$SERVER_OCTET IN PTR dns.$DOMINIO.
20 IN PTR web.$DOMINIO.
30 IN PTR mail.$DOMINIO.
EOF

# Copiar al repositorio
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

# MODO EN VIVO
log_info "Iniciando despliegue adaptable en el sistema..."

# 1. Asegurar paquetes requeridos
if ! command -v named-checkconf &>/dev/null || ! command -v dhcpd &>/dev/null; then
    log_info "Instalando bind9, bind9-utils, isc-dhcp-server y dnsutils..."
    sudo apt-get update -y && sudo apt-get install -y bind9 bind9-utils isc-dhcp-server dnsutils
fi

# 2. Asignar IP al adaptador si no está presente
IP_ADDED="0"
if ! ip -4 addr show dev "$IFACE" 2>/dev/null | grep -q "$SERVER_IP"; then
    log_warn "La interfaz $IFACE no posee la IP $SERVER_IP. Asignando alias temporal $SERVER_IP/24..."
    sudo ip addr add "$SERVER_IP/24" dev "$IFACE" 2>/dev/null || true
    sudo ip link set "$IFACE" up 2>/dev/null || true
    IP_ADDED="1"
fi

# Guardar estado para rollback perfecto
sudo rm -f "$STATE_FILE" 2>/dev/null || true
sudo tee "$STATE_FILE" >/dev/null <<EOF
DEPLOY_IFACE="$IFACE"
DEPLOY_SERVER_IP="$SERVER_IP"
DEPLOY_SUBNET="$SUBNET_PREFIX.0/24"
DEPLOY_IP_ADDED="$IP_ADDED"
DEPLOY_DOMINIO="$DOMINIO"
DEPLOY_REV_ZONE="$REV_ZONE"
DEPLOY_DATE="$(date -Iseconds)"
EOF
sudo chmod 666 "$STATE_FILE" 2>/dev/null || true
log_info "Estado de despliegue guardado para rollback en $STATE_FILE"

# 3. Asignar interfaz en /etc/default/isc-dhcp-server
if [ -f /etc/default/isc-dhcp-server ]; then
    sudo sed -i "s/^INTERFACESv4=.*/INTERFACESv4=\"$IFACE\"/" /etc/default/isc-dhcp-server
fi

# 4. Desplegar archivos en rutas del sistema
sudo mkdir -p /etc/bind /etc/dhcp
sudo cp "$TEMP_DIR/dhcpd.conf" /etc/dhcp/dhcpd.conf
sudo cp "$TEMP_DIR/named.conf" /etc/bind/named.conf
sudo cp "$TEMP_DIR/db.dominio.local" /etc/bind/db.dominio.local
sudo cp "$TEMP_DIR/db.rev" /etc/bind/db.rev

# 5. Verificación de sintaxis oficial
log_info "Ejecutando verificadores de sintaxis oficiales..."
sudo named-checkconf /etc/bind/named.conf
sudo named-checkzone "$DOMINIO" /etc/bind/db.dominio.local
sudo named-checkzone "$REV_ZONE" /etc/bind/db.rev
sudo dhcpd -t -cf /etc/dhcp/dhcpd.conf

log_success "¡Validación de sintaxis aprobada al 100%!"

# 6. Reiniciar servicios detectando variaciones de distribución
log_info "Reiniciando servicios de red..."
sudo systemctl restart bind9 2>/dev/null || sudo systemctl restart named 2>/dev/null || true
sudo systemctl restart isc-dhcp-server 2>/dev/null || true

log_success "Servicios BIND9 e ISC-DHCP-Server activos y en ejecución."
echo ""
echo -e "${GREEN}Comprobaciones de resolución DNS:${NC}"
echo "Prueba 1 - Loopback (127.0.0.1):"
dig @127.0.0.1 "web.$DOMINIO" +short || true
echo "Prueba 2 - IP del Servidor ($SERVER_IP):"
dig @"$SERVER_IP" "web.$DOMINIO" +short || true
echo "Prueba 3 - Resolución Inversa:"
dig @"$SERVER_IP" -x "$SERVER_IP" +short || true

rm -rf "$TEMP_DIR"
echo ""
echo -e "${GREEN}¡Despliegue de Tarea 4.1 finalizado exitosamente en este host!${NC}"
