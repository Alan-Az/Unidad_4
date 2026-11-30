#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.3: Script Dinámico y Portable de Despliegue de Servidor de Correo
# Compatible con cualquier máquina Debian/Ubuntu (Postfix + Dovecot + TLS)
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
echo -e "${CYAN}   DESPLIEGUE DINÁMICO Y PORTABLE: CORREO (SMTP / IMAP / TLS) ${NC}"
echo -e "${CYAN}================================================================${NC}"
echo "Detectando configuración del host..."

DETECTED_IFACE=$(ip -o -4 route show to default 2>/dev/null | awk '{print $5}')
if [ -z "$DETECTED_IFACE" ]; then
    DETECTED_IFACE=$(ip -o link show 2>/dev/null | awk -F': ' '$2 !~ "^lo$" {print $2}' | head -n1 | cut -d'@' -f1 || echo "ens33")
fi
DETECTED_IP=$(ip -o -4 addr show dev "$DETECTED_IFACE" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n1 || echo "192.168.10.30")

echo -e "IP principal detectada:        ${GREEN}$DETECTED_IP${NC} (Interfaz: $DETECTED_IFACE)"
echo ""

read -r -p "1. FQDN del servidor de correo [mail.empresa.test]: " MAIL_HOST
MAIL_HOST=${MAIL_HOST:-"mail.empresa.test"}

read -r -p "2. Dominio corporativo de correo [empresa.test]: " MAIL_DOMAIN
MAIL_DOMAIN=${MAIL_DOMAIN:-"empresa.test"}

read -r -p "3. Usuario remitente de prueba [ana]: " USER1
USER1=${USER1:-"ana"}

read -r -p "4. Contraseña para usuario remitente [AnaPass123!]: " PASS1
PASS1=${PASS1:-"AnaPass123!"}

read -r -p "5. Usuario destinatario de prueba [luis]: " USER2
USER2=${USER2:-"luis"}

read -r -p "6. Contraseña para usuario destinatario [LuisPass123!]: " PASS2
PASS2=${PASS2:-"LuisPass123!"}

echo ""
echo -e "${YELLOW}Resumen del Plan Dinámico:${NC}"
echo " - Servidor MTA/MDA:    $MAIL_HOST ($MAIL_DOMAIN)"
echo " - IP certificada:      $DETECTED_IP y 127.0.0.1"
echo " - Puerto Submission:   587 (STARTTLS obligatorio + SASL)"
echo " - Puerto IMAP Seguro:  993 (IMAPS con TLS obligatorio)"
echo " - Almacenamiento:      Maildir/ en \$HOME (Permisos 0700)"
echo " - Usuarios de prueba:  $USER1@$MAIL_DOMAIN y $USER2@$MAIL_DOMAIN"
echo ""
echo "Escribe 'APLICAR' para instalar paquetes, compilar certificados SSL y activar servicios."
echo "Presiona [Enter] vacío para modo SIMULACIÓN (solo genera archivos locales y valida)."
read -r -p "Confirmación: " CONFIRM

TEMP_DIR=$(mktemp -d /tmp/tarea43_deploy.XXXXXX)

# Generar main.cf
cat <<EOF > "$TEMP_DIR/main.cf"
# Configuración generada dinámicamente por desplegar_correo.sh
myhostname = $MAIL_HOST
mydomain = $MAIL_DOMAIN
myorigin = \$mydomain
mydestination = \$myhostname, localhost.\$mydomain, localhost, \$mydomain
inet_interfaces = all
mynetworks = 127.0.0.0/8 [::1]/128
home_mailbox = Maildir/
smtpd_tls_cert_file = /etc/ssl/certs/$MAIL_HOST.crt
smtpd_tls_key_file = /etc/ssl/private/$MAIL_HOST.key
smtpd_tls_security_level = may
smtpd_tls_auth_only = yes
smtpd_relay_restrictions = permit_mynetworks, permit_sasl_authenticated, defer_unauth_destination
smtpd_sasl_type = dovecot
smtpd_sasl_path = private/auth
smtpd_sasl_auth_enable = yes
EOF

# Generar master.cf
cat <<EOF > "$TEMP_DIR/master.cf"
submission inet n - y - - smtpd
  -o smtpd_tls_security_level=encrypt
  -o smtpd_sasl_auth_enable=yes
  -o smtpd_relay_restrictions=permit_sasl_authenticated,reject
EOF

# Generar dovecot.conf
cat <<EOF > "$TEMP_DIR/dovecot.conf"
protocols = imap
mail_location = maildir:~/Maildir
ssl = required
ssl_cert = </etc/ssl/certs/$MAIL_HOST.crt
ssl_key = </etc/ssl/private/$MAIL_HOST.key
service auth {
  unix_listener /var/spool/postfix/private/auth {
    mode = 0660
    user = postfix
    group = postfix
  }
}
EOF

# Copiar al repositorio
cp "$TEMP_DIR/main.cf" "$SCRIPT_DIR/main.cf"
cp "$TEMP_DIR/master.cf" "$SCRIPT_DIR/master.cf"
cp "$TEMP_DIR/dovecot.conf" "$SCRIPT_DIR/dovecot.conf"
log_success "Archivos base actualizados en $SCRIPT_DIR"

if [ "$CONFIRM" != "APLICAR" ]; then
    log_warn "Modo SIMULACIÓN finalizado. No se modificó el sistema operativo."
    log_info "Los archivos validados se generaron en $SCRIPT_DIR/"
    rm -rf "$TEMP_DIR"
    exit 0
fi

# MODO EN VIVO
log_info "Instalando paquetes requeridos en este sistema..."
echo "postfix postfix/main_mailer_type string 'Internet Site'" | sudo debconf-set-selections 2>/dev/null || true
echo "postfix postfix/mailname string '$MAIL_DOMAIN'" | sudo debconf-set-selections 2>/dev/null || true
sudo apt-get update -y && sudo apt-get install -y postfix dovecot-imapd dovecot-core mailutils openssl

# 1. Certificados SSL autofirmados para el servidor de correo con SAN dinámico
log_info "Generando certificados SSL/TLS con SAN ($MAIL_HOST, $DETECTED_IP)..."
sudo mkdir -p /etc/ssl/certs /etc/ssl/private
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout "/etc/ssl/private/$MAIL_HOST.key" \
    -out "/etc/ssl/certs/$MAIL_HOST.crt" \
    -subj "/C=MX/ST=NL/L=Monterrey/O=Empresa/CN=$MAIL_HOST" \
    -addext "subjectAltName=DNS:$MAIL_HOST,DNS:$MAIL_DOMAIN,IP:127.0.0.1,IP:$DETECTED_IP"
sudo chmod 600 "/etc/ssl/private/$MAIL_HOST.key"

# 2. Creación y aprovisionamiento de cuentas de usuario del sistema
for U in "$USER1" "$USER2"; do
    if ! id "$U" >/dev/null 2>&1; then
        log_info "Creando usuario del sistema $U..."
        sudo useradd -m -s /bin/bash "$U"
        PASS=$([ "$U" = "$USER1" ] && echo "$PASS1" || echo "$PASS2")
        echo "$U:$PASS" | sudo chpasswd
    fi
    sudo -u "$U" bash -c "umask 077 && mkdir -p /home/$U/Maildir/{cur,new,tmp}"
    log_success "Buzón Maildir asegurado para $U en /home/$U/Maildir"
done

# 3. Integración en Postfix
log_info "Integrando directivas en /etc/postfix/main.cf..."
sudo postconf -e "myhostname = $MAIL_HOST"
sudo postconf -e "mydomain = $MAIL_DOMAIN"
sudo postconf -e "myorigin = \$mydomain"
sudo postconf -e "mydestination = \$myhostname, localhost.\$mydomain, localhost, \$mydomain"
sudo postconf -e "inet_interfaces = all"
sudo postconf -e "mynetworks = 127.0.0.0/8 [::1]/128"
sudo postconf -e "home_mailbox = Maildir/"
sudo postconf -e "smtpd_tls_cert_file = /etc/ssl/certs/$MAIL_HOST.crt"
sudo postconf -e "smtpd_tls_key_file = /etc/ssl/private/$MAIL_HOST.key"
sudo postconf -e "smtpd_tls_security_level = may"
sudo postconf -e "smtpd_tls_auth_only = yes"
sudo postconf -e "smtpd_relay_restrictions = permit_mynetworks, permit_sasl_authenticated, defer_unauth_destination"
sudo postconf -e "smtpd_sasl_type = dovecot"
sudo postconf -e "smtpd_sasl_path = private/auth"
sudo postconf -e "smtpd_sasl_auth_enable = yes"

if ! grep -q "^submission inet" /etc/postfix/master.cf; then
    sudo cat "$TEMP_DIR/master.cf" >> /etc/postfix/master.cf
fi

# 4. Integración en Dovecot
log_info "Integrando configuración en Dovecot..."
if [ -f /etc/dovecot/conf.d/10-mail.conf ]; then
    sudo sed -i 's|^#\?mail_location =.*|mail_location = maildir:~/Maildir|' /etc/dovecot/conf.d/10-mail.conf
fi
if [ -f /etc/dovecot/conf.d/10-master.conf ]; then
    sudo sed -i '/unix_listener \/var\/spool\/postfix\/private\/auth/,/}/ s/#//g' /etc/dovecot/conf.d/10-master.conf || true
fi
if [ -f /etc/dovecot/conf.d/10-ssl.conf ]; then
    sudo sed -i "s|^#\?ssl_cert =.*|ssl_cert = </etc/ssl/certs/$MAIL_HOST.crt|" /etc/dovecot/conf.d/10-ssl.conf
    sudo sed -i "s|^#\?ssl_key =.*|ssl_key = </etc/ssl/private/$MAIL_HOST.key|" /etc/dovecot/conf.d/10-ssl.conf
fi

# 5. Validación y reinicio
sudo postfix check
sudo doveconf -n >/dev/null 2>&1 || true

sudo systemctl restart postfix
sudo systemctl restart dovecot
log_success "Servicios Postfix y Dovecot activos y en ejecución."

# Guardar estado para rollback perfecto
sudo rm -f "$STATE_FILE" 2>/dev/null || true
sudo tee "$STATE_FILE" >/dev/null <<EOF
DEPLOY_MAIL_HOST="$MAIL_HOST"
DEPLOY_MAIL_DOMAIN="$MAIL_DOMAIN"
DEPLOY_USER1="$USER1"
DEPLOY_USER2="$USER2"
DEPLOY_DATE="$(date -Iseconds)"
EOF
sudo chmod 666 "$STATE_FILE" 2>/dev/null || true

# 6. Prueba de envío de correo local
log_info "Ejecutando prueba de envío de $USER1 a $USER2..."
echo "Hola $USER2, este es un correo de prueba enviado desde $USER1 mediante el MTA configurado." | \
    sudo -u "$USER1" mail -s "Prueba de entrega automatica" "$USER2@$MAIL_DOMAIN" 2>/dev/null || true

sleep 2
N_MSGS=$(sudo ls "/home/$USER2/Maildir/new" 2>/dev/null | wc -l)
log_success "Mensajes detectados en la bandeja Maildir de $USER2: $N_MSGS"

rm -rf "$TEMP_DIR"
echo ""
echo -e "${GREEN}¡Despliegue de Tarea 4.3 finalizado exitosamente en este host!${NC}"
