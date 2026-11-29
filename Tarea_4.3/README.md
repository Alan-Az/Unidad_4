# Tarea 4.3: correo SMTP e IMAP

Plantillas de laboratorio para Postfix y Dovecot, no desplegadas ni verificadas. Se propone mail.empresa.test en 192.168.10.30 y dos usuarios locales de prueba. Los archivos main.cf, master.cf y dovecot.conf son **fragmentos**, no sustitutos completos de los archivos que instala la distribución. Integrar con cuidado: conservar las configuraciones de entrega, autenticación y seguridad de la distribución. No exponer el servidor a Internet con esta plantilla.

## Recorrido

Cliente de Ana → SMTP submission con TLS y autenticación → Postfix → buzón Maildir de Luis → Dovecot por IMAP con TLS → cliente de Luis.

La tarea 4.1 ya incluye A de mail, MX y SPF básico. Comprueba con `dig @192.168.10.10 empresa.test MX`, `dig @192.168.10.10 mail.empresa.test A` y `dig @192.168.10.10 empresa.test TXT`. SPF del ejemplo autoriza los servidores MX; debe revisarse antes de cualquier uso real.

## Preparación y verificación

Instalar Postfix y Dovecot IMAP desde los repositorios de la distribución. Crear cuentas locales de prueba con contraseñas seguras fuera del repositorio y preparar sus Maildir con `crear-buzon.sh` ejecutado como cada usuario. Integrar los fragmentos y comprobar que la distribución usa autenticación de usuarios del sistema para Dovecot. El certificado y su clave se generan y almacenan fuera del repositorio; el certificado debe corresponder a mail.empresa.test y el cliente debe confiar en su emisor.

El fragmento SMTP exige TLS y autenticación en submission (587). El SMTP de servidor a servidor usa TLS oportunista (`may`); esto no demuestra cifrado obligatorio en todos los intercambios. Para este laboratorio, configurar el cliente para submission 587 con STARTTLS y autenticación e IMAP seguro 993. No habilitar retransmisión anónima ni confiar en toda la subred. Revisar la política efectiva de Postfix y Dovecot antes de arrancar:

```bash
sudo postfix check
sudo postconf -n
sudo doveconf -n
openssl s_client -starttls smtp -connect mail.empresa.test:587 -servername mail.empresa.test
openssl s_client -connect mail.empresa.test:993 -servername mail.empresa.test
```

Las pruebas con OpenSSL muestran la negociación, pero la confianza del certificado requiere validar explícitamente la cadena y el nombre en el cliente o con opciones de verificación apropiadas. Tras reiniciar los servicios, enviar un mensaje entre las dos cuentas mediante Thunderbird u otro cliente, seguir el registro de correo (por ejemplo, `sudo tail -f /var/log/mail.log` si existe en la distribución) y verificar que llega a la bandeja. Guardar capturas reales del identificador y entrega y de la bandeja; no publicar mensajes privados.

## Guion del video

1. Muestra el diagrama y presenta SMTP como el transporte y IMAP como la forma de consultar un buzón; coloca la cámara abajo a la derecha.
2. Muestra los registros DNS A, MX y TXT y explica que identifican el servidor, el receptor del dominio y la política SPF.
3. Explica `main.cf`: el nombre del servidor, el dominio, la entrega local en Maildir, rutas del certificado y restricción de retransmisión.
4. Explica `master.cf`: submission atiende el envío del cliente y exige TLS y autenticación. Explica `dovecot.conf`: IMAP, Maildir, certificado y canal local de autenticación para Postfix.
5. Abre el registro en tiempo real; envía un correo desde Ana a Luis con un asunto reconocible. Señala el identificador y el resultado de entrega reales.
6. Abre la bandeja de Luis, muestra el mismo asunto y contenido y explica cómo el cliente recupera el mensaje por IMAP.
7. Presenta los resultados observados y agrega al PDF el diagrama, las capturas y el registro de entrega.
