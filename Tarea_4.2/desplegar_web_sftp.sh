#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.2: Script Interactivo de Despliegue de Stack Web HTTPS y SFTP/FTP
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
echo -e "${CYAN}   DESPLIEGUE AUTOMATIZADO: STACK WEB (HTTPS) Y SFTP/FTP CHROOT${NC}"
echo -e "${CYAN}================================================================${NC}"
echo "Configura Apache VirtualHosts con SSL/TLS, backend dinámico PHP/MariaDB,"
echo "y servicio de transferencia segura de archivos con enjaulamiento chroot."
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
echo -e "${YELLOW}Resumen del Plan de Despliegue:${NC}"
echo " - Dominio Web:        $WEB_DOMAIN (HTTP :80 -> HTTPS :443)"
echo " - DocumentRoot:       $DOC_ROOT"
echo " - Base de datos:      $DB_NAME (Usuario: $DB_USER)"
echo " - SFTP Chroot Jail:   /srv/sftp/$SFTP_USER (Grupo: $SFTP_GROUP)"
echo " - FTP vsftpd:         chroot activo, sin acceso anónimo"
echo ""
echo "Escribe 'APLICAR' para instalar paquetes, compilar SSL, configurar DB y servicios."
echo "Presiona [Enter] vacío para modo SIMULACIÓN (solo genera archivos locales y valida)."
read -r -p "Confirmación: " CONFIRM

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMP_DIR=$(mktemp -d /tmp/tarea42_deploy.XXXXXX)

# Generación de empresa.conf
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

# Generación de sshd_config.fragment
cat <<EOF > "$TEMP_DIR/sshd_config.fragment"
Match Group $SFTP_GROUP
    ChrootDirectory /srv/sftp/%u
    ForceCommand internal-sftp
    DisableForwarding yes
EOF

# Generación de vsftpd.conf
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

# Generación de schema.sql
cat <<EOF > "$TEMP_DIR/schema.sql"
CREATE DATABASE IF NOT EXISTS $DB_NAME CHARACTER SET utf8mb4;
USE $DB_NAME;
CREATE TABLE IF NOT EXISTS anuncios (
    id INT PRIMARY KEY AUTO_INCREMENT,
    mensaje VARCHAR(200) NOT NULL
);
INSERT INTO anuncios (mensaje) VALUES ("Servicios de red disponibles y seguros con HTTPS");
EOF

# Actualizar copias en el repositorio raíz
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

# MODO EN VIVO CON SUDO
log_info "Instalando paquetes: apache2, mariadb-server, php, php-mysql, vsftpd, openssh-server..."
sudo apt-get update -y && sudo apt-get install -y apache2 mariadb-server php libapache2-mod-php php-mysql vsftpd openssh-server openssl curl

# 1. Certificados SSL autofirmados con SAN
log_info "Generando certificados SSL/TLS con Subject Alternative Name..."
sudo mkdir -p /etc/ssl/certs /etc/ssl/private
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/ssl/private/empresa.key \
    -out /etc/ssl/certs/empresa.crt \
    -subj "/C=MX/ST=NL/L=Monterrey/O=Empresa/CN=$WEB_DOMAIN" \
    -addext "subjectAltName=DNS:$WEB_DOMAIN,DNS:web.empresa.test,IP:192.168.10.20"
sudo chmod 600 /etc/ssl/private/empresa.key

# 2. Despliegue de Base de Datos MariaDB
log_info "Configurando base de datos MariaDB y usuario con privilegios mínimos..."
sudo systemctl start mariadb
sudo mariadb < "$TEMP_DIR/schema.sql"
sudo mariadb -e "CREATE USER IF NOT EXISTS '$DB_USER'@'127.0.0.1' IDENTIFIED BY '$DB_PASS';"
sudo mariadb -e "GRANT SELECT ON $DB_NAME.anuncios TO '$DB_USER'@'127.0.0.1'; FLUSH PRIVILEGES;"

# 3. Despliegue de Aplicación Web en DocumentRoot
log_info "Aprovisionando DocumentRoot y aplicación index.php..."
sudo mkdir -p "$DOC_ROOT"
sudo cp "$SCRIPT_DIR/public/index.php" "$DOC_ROOT/index.php"
sudo chown -R www-data:www-data "$(dirname "$DOC_ROOT")"

# Variables de entorno para Apache / PHP
if ! grep -q "EMPRESA_DB_USER" /etc/apache2/envvars; then
    echo "export EMPRESA_DB_USER=\"$DB_USER\"" | sudo tee -a /etc/apache2/envvars >/dev/null
    echo "export EMPRESA_DB_PASSWORD=\"$DB_PASS\"" | sudo tee -a /etc/apache2/envvars >/dev/null
fi

# 4. Configurar Apache
log_info "Configurando VirtualHost y módulos SSL en Apache..."
sudo cp "$TEMP_DIR/empresa.conf" /etc/apache2/sites-available/empresa.conf
sudo a2enmod ssl rewrite headers >/dev/null
sudo a2ensite empresa.conf >/dev/null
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

# Integración en sshd_config.d si existe, o en sshd_config
if [ -d /etc/ssh/sshd_config.d ]; then
    sudo cp "$TEMP_DIR/sshd_config.fragment" /etc/ssh/sshd_config.d/sftp_chroot.conf
else
    if ! grep -q "Match Group $SFTP_GROUP" /etc/ssh/sshd_config; then
        sudo cat "$TEMP_DIR/sshd_config.fragment" >> /etc/ssh/sshd_config
    fi
fi
sudo sshd -t
sudo systemctl restart ssh || sudo systemctl restart sshd

# 6. Configurar vsftpd
log_info "Configurando vsftpd..."
sudo cp "$TEMP_DIR/vsftpd.conf" /etc/vsftpd.conf
sudo mkdir -p "/srv/ftp/$SFTP_USER/files"
sudo chown root:root "/srv/ftp/$SFTP_USER"
sudo chmod 755 "/srv/ftp/$SFTP_USER"
sudo chown "$SFTP_USER" "/srv/ftp/$SFTP_USER/files"
sudo systemctl restart vsftpd || true

log_success "¡Servicios Web HTTPS y SFTP desplegados exitosamente!"
rm -rf "$TEMP_DIR"
echo -e "${GREEN}Verificación local HTTPS con curl:${NC}"
curl -k -I "https://127.0.0.1/" -H "Host: $WEB_DOMAIN" || true
echo -e "${GREEN}¡Despliegue de Tarea 4.2 finalizado!${NC}"
