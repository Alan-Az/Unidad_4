#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.2: Script de Reversión y Limpieza (Rollback) de Web HTTPS y SFTP/FTP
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
echo -e "${CYAN}   REVERSIÓN Y LIMPIEZA: STACK WEB (HTTPS) Y SFTP/FTP CHROOT   ${NC}"
echo -e "${CYAN}================================================================${NC}"
echo "Este script elimina el VirtualHost, la base de datos MariaDB, los"
echo "certificados SSL, el DocumentRoot, el usuario/grupo SFTP y las jaulas."
echo ""
echo "Escribe 'DESHACER' para proceder con la limpieza total del sistema."
echo "Presiona [Enter] vacío para cancelar."
read -r -p "Confirmación: " CONFIRM

if [ "$CONFIRM" != "DESHACER" ]; then
    log_warn "Operación cancelada. No se realizaron cambios en el sistema."
    exit 0
fi

read -r -p "Nombre del usuario SFTP a eliminar [usuario1]: " SFTP_USER
SFTP_USER=${SFTP_USER:-"usuario1"}

read -r -p "Nombre de la base de datos a eliminar [empresa]: " DB_NAME
DB_NAME=${DB_NAME:-"empresa"}

read -r -p "Usuario de base de datos a eliminar [webuser]: " DB_USER
DB_USER=${DB_USER:-"webuser"}

log_info "1. Deshabilitando y eliminando VirtualHost de Apache..."
sudo a2dissite empresa.conf 2>/dev/null || true
sudo rm -f /etc/apache2/sites-available/empresa.conf
sudo rm -rf /var/www/empresa

# Limpiar variables de entorno en envvars
if [ -f /etc/apache2/envvars ]; then
    sudo sed -i '/EMPRESA_DB_USER/d' /etc/apache2/envvars
    sudo sed -i '/EMPRESA_DB_PASSWORD/d' /etc/apache2/envvars
fi

# Eliminar certificados SSL
sudo rm -f /etc/ssl/certs/empresa.crt /etc/ssl/private/empresa.key
sudo systemctl reload apache2 2>/dev/null || true

log_info "2. Eliminando base de datos MariaDB y usuario..."
if command -v mariadb &>/dev/null; then
    sudo mariadb -e "DROP DATABASE IF EXISTS $DB_NAME; DROP USER IF EXISTS '$DB_USER'@'127.0.0.1'; FLUSH PRIVILEGES;" 2>/dev/null || true
fi

log_info "3. Eliminando usuario SFTP, grupo y carpetas de enjaulamiento..."
if id "$SFTP_USER" >/dev/null 2>&1; then
    sudo userdel -r "$SFTP_USER" 2>/dev/null || true
fi
if getent group sftpusers >/dev/null; then
    sudo groupdel sftpusers 2>/dev/null || true
fi

sudo rm -rf /srv/sftp /srv/ftp
sudo rm -f /etc/ssh/sshd_config.d/sftp_chroot.conf

# Si se insertó directo en /etc/ssh/sshd_config, limpiarlo
if grep -q "Match Group sftpusers" /etc/ssh/sshd_config 2>/dev/null; then
    sudo sed -i '/Match Group sftpusers/,+3d' /etc/ssh/sshd_config || true
fi
sudo systemctl restart ssh 2>/dev/null || sudo systemctl restart sshd 2>/dev/null || true

log_info "4. Deteniendo y limpiando vsftpd..."
sudo systemctl stop vsftpd 2>/dev/null || true

log_success "¡Limpieza de Tarea 4.2 finalizada con éxito!"
echo "El sistema ha regresado a su estado previo sin servicios web ni usuarios residuales."
echo "Podes volver a ejecutar './desplegar_web_sftp.sh' cuando desees."
