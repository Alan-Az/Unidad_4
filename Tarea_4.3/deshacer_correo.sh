#!/usr/bin/env bash
# ==============================================================================
# Tarea 4.3: Script Dinámico de Reversión y Limpieza (Rollback) de Correo
# Lee el estado guardado por desplegar_correo.sh o detecta recursos del host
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
echo -e "${CYAN}   REVERSIÓN Y LIMPIEZA DINÁMICA: SERVIDOR DE CORREO          ${NC}"
echo -e "${CYAN}================================================================${NC}"

# Cargar estado si existe
if [ -f "$STATE_FILE" ]; then
    log_info "Recibiendo metadatos del despliegue anterior desde $STATE_FILE:"
    # shellcheck disable=SC1090
    source "$STATE_FILE"
    echo " - Servidor MTA:   ${DEPLOY_MAIL_HOST:-Desconocido}"
    echo " - Dominio:        ${DEPLOY_MAIL_DOMAIN:-Desconocido}"
    echo " - Usuario 1:      ${DEPLOY_USER1:-Desconocido}"
    echo " - Usuario 2:      ${DEPLOY_USER2:-Desconocido}"
    echo " - Fecha:          ${DEPLOY_DATE:-Desconocida}"
else
    log_warn "No se encontró archivo de estado previo. Se usarán valores predeterminados."
    DEPLOY_MAIL_HOST="mail.empresa.test"
    DEPLOY_USER1="ana"
    DEPLOY_USER2="luis"
fi

echo ""
echo "Escribe 'DESHACER' para proceder con la limpieza total del sistema."
echo "Presiona [Enter] vacío para cancelar."
read -r -p "Confirmación: " CONFIRM

if [ "$CONFIRM" != "DESHACER" ]; then
    log_warn "Operación cancelada. No se realizaron cambios en el sistema."
    exit 0
fi

log_info "1. Purgando colas de correo activas y deteniendo demonios..."
if command -v postsuper &>/dev/null; then
    sudo postsuper -d ALL 2>/dev/null || true
fi
sudo systemctl stop postfix 2>/dev/null || true
sudo systemctl stop dovecot 2>/dev/null || true

log_info "2. Eliminando usuarios de prueba y buzones Maildir..."
for U in "${DEPLOY_USER1:-ana}" "${DEPLOY_USER2:-luis}"; do
    if id "$U" >/dev/null 2>&1; then
        sudo userdel -r "$U" 2>/dev/null || true
        log_success "Usuario y home eliminados: $U"
    fi
done

log_info "3. Eliminando certificados SSL de correo..."
sudo rm -f "/etc/ssl/certs/${DEPLOY_MAIL_HOST:-mail.empresa.test}.crt" "/etc/ssl/private/${DEPLOY_MAIL_HOST:-mail.empresa.test}.key"

log_info "4. Limpiando directivas de Postfix en main.cf y master.cf..."
if [ -f /etc/postfix/main.cf ]; then
    sudo postconf -X home_mailbox 2>/dev/null || true
    sudo postconf -X smtpd_sasl_type 2>/dev/null || true
    sudo postconf -X smtpd_sasl_path 2>/dev/null || true
    sudo postconf -X smtpd_sasl_auth_enable 2>/dev/null || true
fi

if [ -f /etc/postfix/master.cf ]; then
    sudo sed -i '/^submission inet/,+3d' /etc/postfix/master.cf || true
fi

log_info "5. Restaurando configuración de Dovecot..."
if [ -f /etc/dovecot/conf.d/10-mail.conf ]; then
    sudo sed -i 's|^mail_location =.*|#mail_location =|' /etc/dovecot/conf.d/10-mail.conf || true
fi

rm -f "$STATE_FILE"
log_success "¡Limpieza de Tarea 4.3 finalizada con éxito en este equipo!"
echo "Podes volver a ejecutar './desplegar_correo.sh' cuando desees."
