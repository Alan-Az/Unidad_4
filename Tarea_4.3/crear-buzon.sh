#!/bin/sh
# Preparar el formato Maildir para una cuenta local existente.
# Ejecutar como ese usuario; no crea cuentas ni contraseñas.
set -eu
umask 077
mkdir -p "$HOME/Maildir/cur" "$HOME/Maildir/new" "$HOME/Maildir/tmp"
printf '%s\n' "Buzón Maildir preparado para el usuario actual."
