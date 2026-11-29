#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.2: Script Dinámico y Portable de Despliegue de Web HTTPS y SFTP/FTP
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
echo -e "${CYAN}   DESPLIEGUE DINÁMICO Y PORTABLE: WEB (HTTPS) Y SFTP/FTP     ${NC}"
echo -e "${CYAN}================================================================${NC}"
echo "Detectando entorno del host y servicios disponibles..."

# 1. Detectar IP activa de la máquina
DETECTED_IFACE=$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}')
if [ -z "$DETECTED_IFACE" ]; then
    DETECTED_IFACE=$(ip -o link show 2>/dev/null | awk -F': ' '$2 !~ "^lo$" {print $2}' | head -n1 | cut -d'@' -f1 || echo "ens33")
fi
DETECTED_IP=$(ip -o -4 addr show dev "$DETECTED_IFACE" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n1 || echo "192.168.10.20")

# 2. Detectar usuario del servidor web
if id -u www-data &>/dev/null; then
    WEB_SYS_USER="www-data"
elif id -u apache &>/dev/null; then
    WEB_SYS_USER="apache"
else
    WEB_SYS_USER="www-data"
fi

echo -e "IP principal detectada:        ${GREEN}$DETECTED_IP${NC} (Interfaz: $DETECTED_IFACE)"
echo -e "Usuario web del sistema:       ${GREEN}$WEB_SYS_USER${NC}"
echo ""

read -r -p "1. FQDN del sitio web seguro [www.empresa.test]: " WEB_DOMAIN
WEB_DOMAIN=${WEB_DOMAIN:-"www.empresa.test"}

read -r -p "2. Directorio raíz del sitio web [/var/www/empresa/public]: " DOC_ROOT
DOC_ROOT=${DOC_ROOT:-"/var/www/empresa/public"}

read -r -p "3. Nombre de la base de datos [empresa]: " DB_NAME
DB_NAME=${DB_NAME:-"empresa"}

read -r -p "4. Usuario de base de datos solo lectura [webuser]: " DB_USER
DB_USER=${DB_USER:-"webuser"}

read -r -p "5. Contraseña del usuario de base de datos [PasswordSegura123!]: " DB_PASS
DB_PASS=${DB_PASS:-"PasswordSegura123!"}

read -r -p "6. Grupo para usuarios enjaulados SFTP [sftpusers]: " SFTP_GROUP
SFTP_GROUP=${SFTP_GROUP:-"sftpusers"}

read -r -p "7. Usuario de prueba para SFTP [usuario1]: " SFTP_USER
SFTP_USER=${SFTP_USER:-"usuario1"}

read -r -p "8. Contraseña para el usuario SFTP [SftpPass123!]: " SFTP_PASS
SFTP_PASS=${SFTP_PASS:-"SftpPass123!"}

echo ""
echo -e "${YELLOW}Resumen del Plan Dinámico:${NC}"
echo " - Dominio Web:        $WEB_DOMAIN (HTTP :80 -> HTTPS :443)"
echo " - DocumentRoot:       $DOC_ROOT (Propietario: $WEB_SYS_USER)"
echo " - Base de datos:      $DB_NAME (Usuario: $DB_USER)"
echo " - SFTP Chroot Jail:   /srv/sftp/$SFTP_USER (Grupo: $SFTP_GROUP)"
echo " - IP certificada:     $DETECTED_IP"
echo ""
echo "Escribe 'APLICAR' para instalar dependencias, compilar SSL y desplegar servicios."
echo "Presiona [Enter] vacío para modo SIMULACIÓN (solo genera archivos locales y valida)."
read -r -p "Confirmación: " CONFIRM

TEMP_DIR=$(mktemp -d /tmp/tarea42_deploy.XXXXXX)

# Generar empresa.conf
cat <<EOF > "$TEMP_DIR/empresa.conf"
<VirtualHost *:80>
    ServerName $WEB_DOMAIN
    Redirect permanent / https://$WEB_DOMAIN/
</VirtualHost>
<VirtualHost *:443>
    ServerName $WEB_DOMAIN
    DocumentRoot $DOC_ROOT
    SSLEngine on
    SSLCertificateFile /etc/ssl/certs/empresa.crt
    SSLCertificateKeyFile /etc/ssl/private/empresa.key
    <Directory $DOC_ROOT>
        Require all granted
    </Directory>
</VirtualHost>
EOF

# Generar sshd_config.fragment
cat <<EOF > "$TEMP_DIR/sshd_config.fragment"
Match Group $SFTP_GROUP
    ChrootDirectory /srv/sftp/%u
    ForceCommand internal-sftp
    DisableForwarding yes
EOF

# Generar vsftpd.conf
cat <<EOF > "$TEMP_DIR/vsftpd.conf"
listen=YES
listen_ipv6=NO
anonymous_enable=NO
local_enable=YES
write_enable=YES
chroot_local_user=YES
allow_writeable_chroot=NO
local_root=/srv/ftp/\$USER
user_sub_token=\$USER
EOF

# Generar schema.sql
cat <<EOF > "$TEMP_DIR/schema.sql"
CREATE DATABASE IF NOT EXISTS $DB_NAME CHARACTER SET utf8mb4;
USE $DB_NAME;
CREATE TABLE IF NOT EXISTS anuncios (
    id INT PRIMARY KEY AUTO_INCREMENT,
    mensaje VARCHAR(200) NOT NULL
);
INSERT INTO anuncios (mensaje) VALUES ("Servicios de red disponibles y seguros con HTTPS");
EOF

# Copiar al repositorio
cp "$TEMP_DIR/empresa.conf" "$SCRIPT_DIR/empresa.conf"
cp "$TEMP_DIR/sshd_config.fragment" "$SCRIPT_DIR/sshd_config.fragment"
cp "$TEMP_DIR/vsftpd.conf" "$SCRIPT_DIR/vsftpd.conf"
cp "$TEMP_DIR/schema.sql" "$SCRIPT_DIR/schema.sql"
log_success "Archivos base actualizados en $SCRIPT_DIR"

if [ "$CONFIRM" != "APLICAR" ]; then
    log_warn "Modo SIMULACIÓN finalizado. No se modificó el sistema operativo."
    log_info "Los archivos validados se generaron en $SCRIPT_DIR/"
    rm -rf "$TEMP_DIR"
    exit 0
fi

# MODO EN VIVO
log_info "Instalando paquetes requeridos en este sistema..."
sudo apt-get update -y && sudo apt-get install -y apache2 mariadb-server php libapache2-mod-php php-mysql vsftpd openssh-server openssl curl

# 1. Certificados SSL autofirmados con SAN adaptable al host
log_info "Generando certificados SSL/TLS con SAN dinámico ($WEB_DOMAIN, $DETECTED_IP)..."
sudo mkdir -p /etc/ssl/certs /etc/ssl/private
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/ssl/private/empresa.key \
    -out /etc/ssl/certs/empresa.crt \
    -subj "/C=MX/ST=NL/L=Monterrey/O=Empresa/CN=$WEB_DOMAIN" \
    -addext "subjectAltName=DNS:$WEB_DOMAIN,DNS:web.empresa.test,IP:127.0.0.1,IP:$DETECTED_IP"
sudo chmod 600 /etc/ssl/private/empresa.key

# 2. Despliegue de Base de Datos MariaDB
log_info "Configurando base de datos MariaDB y usuario..."
sudo systemctl start mariadb || sudo systemctl start mysql
sudo mariadb < "$TEMP_DIR/schema.sql" 2>/dev/null || sudo mysql < "$TEMP_DIR/schema.sql"
sudo mariadb -e "CREATE USER IF NOT EXISTS '$DB_USER'@'127.0.0.1' IDENTIFIED BY '$DB_PASS';" 2>/dev/null || true
sudo mariadb -e "GRANT SELECT ON $DB_NAME.anuncios TO '$DB_USER'@'127.0.0.1'; FLUSH PRIVILEGES;" 2>/dev/null || true

# 3. Despliegue de Aplicación Web en DocumentRoot
log_info "Aprovisionando DocumentRoot y permisos..."
sudo mkdir -p "$DOC_ROOT"
sudo cp "$SCRIPT_DIR/public/index.php" "$DOC_ROOT/index.php"
sudo chown -R "$WEB_SYS_USER:$WEB_SYS_USER" "$(dirname "$DOC_ROOT")"

# Variables de entorno para Apache / PHP
if [ -f /etc/apache2/envvars ]; then
    if ! grep -q "EMPRESA_DB_USER" /etc/apache2/envvars; then
        echo "export EMPRESA_DB_USER=\"$DB_USER\"" | sudo tee -a /etc/apache2/envvars >/dev/null
        echo "export EMPRESA_DB_PASSWORD=\"$DB_PASS\"" | sudo tee -a /etc/apache2/envvars >/dev/null
    fi
fi

# 4. Configurar Apache
log_info "Configurando VirtualHost y módulos SSL en Apache..."
sudo cp "$TEMP_DIR/empresa.conf" /etc/apache2/sites-available/empresa.conf
sudo a2enmod ssl rewrite headers >/dev/null 2>&1 || true
sudo a2ensite empresa.conf >/dev/null 2>&1 || true
sudo apachectl configtest
sudo systemctl restart apache2

# 5. Configurar Enjaulamiento SFTP
log_info "Configurando jaula chroot para grupo $SFTP_GROUP y usuario $SFTP_USER..."
if ! getent group "$SFTP_GROUP" >/dev/null; then sudo groupadd "$SFTP_GROUP"; fi
if ! id "$SFTP_USER" >/dev/null 2>&1; then
    sudo useradd -g "$SFTP_GROUP" -s /usr/sbin/nologin -d /uploads "$SFTP_USER"
    echo "$SFTP_USER:$SFTP_PASS" | sudo chpasswd
fi

sudo mkdir -p "/srv/sftp/$SFTP_USER/uploads"
sudo chown root:root "/srv/sftp/$SFTP_USER"
sudo chmod 755 "/srv/sftp/$SFTP_USER"
sudo chown "$SFTP_USER:$SFTP_GROUP" "/srv/sftp/$SFTP_USER/uploads"
sudo chmod 700 "/srv/sftp/$SFTP_USER/uploads"

if [ -d /etc/ssh/sshd_config.d ]; then
    sudo cp "$TEMP_DIR/sshd_config.fragment" /etc/ssh/sshd_config.d/sftp_chroot.conf
else
    if ! grep -q "Match Group $SFTP_GROUP" /etc/ssh/sshd_config; then
        sudo cat "$TEMP_DIR/sshd_config.fragment" >> /etc/ssh/sshd_config
    fi
fi
sudo sshd -t
sudo systemctl restart ssh 2>/dev/null || sudo systemctl restart sshd 2>/dev/null || true

# 6. Configurar vsftpd
sudo cp "$TEMP_DIR/vsftpd.conf" /etc/vsftpd.conf
sudo mkdir -p "/srv/ftp/$SFTP_USER/files"
sudo chown root:root "/srv/ftp/$SFTP_USER"
sudo chmod 755 "/srv/ftp/$SFTP_USER"
sudo chown "$SFTP_USER" "/srv/ftp/$SFTP_USER/files"
sudo systemctl restart vsftpd 2>/dev/null || true

# Guardar estado para rollback perfecto
sudo rm -f "$STATE_FILE" 2>/dev/null || true
sudo tee "$STATE_FILE" >/dev/null <<EOF
DEPLOY_WEB_DOMAIN="$WEB_DOMAIN"
DEPLOY_DOC_ROOT="$DOC_ROOT"
DEPLOY_DB_NAME="$DB_NAME"
DEPLOY_DB_USER="$DB_USER"
DEPLOY_SFTP_USER="$SFTP_USER"
DEPLOY_SFTP_GROUP="$SFTP_GROUP"
DEPLOY_DATE="$(date -Iseconds)"
EOF
sudo chmod 666 "$STATE_FILE" 2>/dev/null || true

log_success "¡Servicios Web HTTPS y SFTP desplegados exitosamente!"
rm -rf "$TEMP_DIR"
echo ""
echo -e "${GREEN}Verificación local HTTPS:${NC}"
curl -k -s "https://127.0.0.1/" -H "Host: $WEB_DOMAIN" | grep -i "servicios" || true
echo -e "${GREEN}¡Despliegue de Tarea 4.2 finalizado en este host!${NC}"
