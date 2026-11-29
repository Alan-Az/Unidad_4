#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.2: Script Dinámico de Reversión y Limpieza (Rollback) de Web y SFTP
# Lee el estado guardado por desplegar_web_sftp.sh o detecta recursos del host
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
echo -e "${CYAN}   REVERSIÓN Y LIMPIEZA DINÁMICA: WEB (HTTPS) Y SFTP/FTP      ${NC}"
echo -e "${CYAN}================================================================${NC}"

# Cargar estado si existe
if [ -f "$STATE_FILE" ]; then
    log_info "Recibiendo metadatos del despliegue anterior desde $STATE_FILE:"
    # shellcheck disable=SC1090
    source "$STATE_FILE"
    echo " - Dominio:        ${DEPLOY_WEB_DOMAIN:-Desconocido}"
    echo " - DocumentRoot:   ${DEPLOY_DOC_ROOT:-Desconocido}"
    echo " - Base de datos:  ${DEPLOY_DB_NAME:-Desconocida}"
    echo " - Usuario DB:     ${DEPLOY_DB_USER:-Desconocido}"
    echo " - Usuario SFTP:   ${DEPLOY_SFTP_USER:-Desconocido}"
    echo " - Fecha:          ${DEPLOY_DATE:-Desconocida}"
else
    log_warn "No se encontró archivo de estado previo. Se usarán valores predeterminados."
    DEPLOY_WEB_DOMAIN="www.empresa.test"
    DEPLOY_DOC_ROOT="/var/www/empresa/public"
    DEPLOY_DB_NAME="empresa"
    DEPLOY_DB_USER="webuser"
    DEPLOY_SFTP_USER="usuario1"
    DEPLOY_SFTP_GROUP="sftpusers"
fi

echo ""
echo "Escribe 'DESHACER' para proceder con la limpieza total del sistema."
echo "Presiona [Enter] vacío para cancelar."
read -r -p "Confirmación: " CONFIRM

if [ "$CONFIRM" != "DESHACER" ]; then
    log_warn "Operación cancelada. No se realizaron cambios en el sistema."
    exit 0
fi

log_info "1. Deshabilitando y eliminando VirtualHost de Apache..."
sudo a2dissite empresa.conf 2>/dev/null || true
sudo rm -f /etc/apache2/sites-available/empresa.conf
if [ -n "${DEPLOY_DOC_ROOT:-}" ]; then
    sudo rm -rf "$(dirname "$DEPLOY_DOC_ROOT")" 2>/dev/null || sudo rm -rf "$DEPLOY_DOC_ROOT"
fi

if [ -f /etc/apache2/envvars ]; then
    sudo sed -i '/EMPRESA_DB_USER/d' /etc/apache2/envvars
    sudo sed -i '/EMPRESA_DB_PASSWORD/d' /etc/apache2/envvars
fi

sudo rm -f /etc/ssl/certs/empresa.crt /etc/ssl/private/empresa.key
sudo systemctl reload apache2 2>/dev/null || true

log_info "2. Eliminando base de datos MariaDB y usuario..."
if command -v mariadb &>/dev/null; then
    sudo mariadb -e "DROP DATABASE IF EXISTS ${DEPLOY_DB_NAME:-empresa}; DROP USER IF EXISTS '${DEPLOY_DB_USER:-webuser}'@'127.0.0.1'; FLUSH PRIVILEGES;" 2>/dev/null || true
elif command -v mysql &>/dev/null; then
    sudo mysql -e "DROP DATABASE IF EXISTS ${DEPLOY_DB_NAME:-empresa}; DROP USER IF EXISTS '${DEPLOY_DB_USER:-webuser}'@'127.0.0.1'; FLUSH PRIVILEGES;" 2>/dev/null || true
fi

log_info "3. Eliminando usuario SFTP, grupo y jaula chroot..."
if [ -n "${DEPLOY_SFTP_USER:-}" ] && id "$DEPLOY_SFTP_USER" >/dev/null 2>&1; then
    sudo userdel -r "$DEPLOY_SFTP_USER" 2>/dev/null || true
fi
if [ -n "${DEPLOY_SFTP_GROUP:-}" ] && getent group "$DEPLOY_SFTP_GROUP" >/dev/null; then
    sudo groupdel "$DEPLOY_SFTP_GROUP" 2>/dev/null || true
fi

sudo rm -rf /srv/sftp /srv/ftp
sudo rm -f /etc/ssh/sshd_config.d/sftp_chroot.conf

if grep -q "Match Group" /etc/ssh/sshd_config 2>/dev/null; then
    sudo sed -i '/Match Group/,+3d' /etc/ssh/sshd_config || true
fi
sudo systemctl restart ssh 2>/dev/null || sudo systemctl restart sshd 2>/dev/null || true

log_info "4. Deteniendo vsftpd..."
sudo systemctl stop vsftpd 2>/dev/null || true

rm -f "$STATE_FILE"
log_success "¡Limpieza de Tarea 4.2 finalizada con éxito en este equipo!"
echo "Podes volver a ejecutar './desplegar_web_sftp.sh' cuando desees."
