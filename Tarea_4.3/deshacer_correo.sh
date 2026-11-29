#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.3: Script de Reversión y Limpieza (Rollback) de Servidor de Correo
# Plataforma: Debian / Ubuntu Server (Postfix + Dovecot)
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
echo -e "${CYAN}   REVERSIÓN Y LIMPIEZA: SERVIDOR DE CORREO (SMTP / IMAP / TLS) ${NC}"
echo -e "${CYAN}================================================================${NC}"
echo "Este script elimina las cuentas y buzones Maildir de prueba, purga las"
echo "colas de correo, elimina los certificados SSL y remueve la configuración"
echo "de submission y SASL en Postfix y Dovecot."
echo ""
echo "Escribe 'DESHACER' para proceder con la limpieza total del sistema."
echo "Presiona [Enter] vacío para cancelar."
read -r -p "Confirmación: " CONFIRM

if [ "$CONFIRM" != "DESHACER" ]; then
    log_warn "Operación cancelada. No se realizaron cambios en el sistema."
    exit 0
fi

read -r -p "Usuario remitente a eliminar [ana]: " USER1
USER1=${USER1:-"ana"}

read -r -p "Usuario destinatario a eliminar [luis]: " USER2
USER2=${USER2:-"luis"}

log_info "1. Purgando colas de correo activas y deteniendo demonios..."
if command -v postsuper &>/dev/null; then
    sudo postsuper -d ALL 2>/dev/null || true
fi
sudo systemctl stop postfix 2>/dev/null || true
sudo systemctl stop dovecot 2>/dev/null || true

log_info "2. Eliminando usuarios de prueba y buzones Maildir..."
for U in "$USER1" "$USER2"; do
    if id "$U" >/dev/null 2>&1; then
        sudo userdel -r "$U" 2>/dev/null || true
        log_success "Usuario y home eliminados: $U"
    fi
done

log_info "3. Eliminando certificados SSL de correo..."
sudo rm -f /etc/ssl/certs/mail.*.crt /etc/ssl/private/mail.*.key

log_info "4. Limpiando directivas de Postfix en main.cf y master.cf..."
if [ -f /etc/postfix/main.cf ]; then
    sudo postconf -X home_mailbox 2>/dev/null || true
    sudo postconf -X smtpd_sasl_type 2>/dev/null || true
    sudo postconf -X smtpd_sasl_path 2>/dev/null || true
    sudo postconf -X smtpd_sasl_auth_enable 2>/dev/null || true
fi

# Remover bloque submission de master.cf
if [ -f /etc/postfix/master.cf ]; then
    sudo sed -i '/^submission inet/,+3d' /etc/postfix/master.cf || true
fi

log_info "5. Restaurando configuración de Dovecot..."
if [ -f /etc/dovecot/conf.d/10-mail.conf ]; then
    sudo sed -i 's|^mail_location =.*|#mail_location =|' /etc/dovecot/conf.d/10-mail.conf || true
fi

log_success "¡Limpieza de Tarea 4.3 finalizada con éxito!"
echo "El sistema ha quedado limpio y libre de colas, buzones y configuraciones de prueba."
echo "Podes volver a ejecutar './desplegar_correo.sh' cuando desees."
