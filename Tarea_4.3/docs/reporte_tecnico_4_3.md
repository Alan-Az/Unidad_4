# Documento Técnico — Tarea 4.3: Implementación y Aseguramiento de Servidor de Correo (SMTP/IMAP)

**Unidad 4:** Servidores DNS, Web, FTP, DHCP, Correos  
**Competencia Específica:** Instala, configura y administra los diferentes servicios proporcionados bajo el esquema cliente/servidor para distintos sistemas operativos por medio de interfaz gráfica y línea de comandos.

---

## 1. Arquitectura y Flujo de Mensajería Corporativa

Se implementa un sistema de correo electrónico basado en el estándar cliente/servidor para el dominio `empresa.test`, desplegado en el servidor `192.168.10.30` (`mail.empresa.test`).

### Diagrama de Flujo de Transporte y Recuperación

```text
  [ Emisor: Ana ]                                                [ Receptor: Luis ]
(ana@empresa.test)                                              (luis@empresa.test)
        │                                                                ▲
        │ 1. Enviar correo                                               │ 5. Consultar correo
        │ (Puerto 587 Submission / TLS + SASL)                           │ (Puerto 993 IMAPS / TLS)
        ▼                                                                │
┌───────────────────────────────┐                                ┌───────┴───────────────────────┐
│        Postfix (MTA)          │                                │         Dovecot (MDA)         │
│  - Valida STARTTLS            │                                │  - Valida credenciales IMAP   │
│  - Autentica vía SASL/Dovecot │                                │  - Lee formato Maildir        │
│  - Verifica política relay    │                                └───────────────▲───────────────┘
└───────────────┬───────────────┘                                                │
                │                                                                │
                │ 2. Entrega local                                               │ 4. Lectura
                ▼                                                                │
        ┌────────────────────────────────────────────────────────────────────────┴───────┐
        │                          Almacén Local: Maildir                                │
        │                     /home/luis/Maildir/{cur, new, tmp}                         │
        │                     (3. Mensaje depositado en estado 'new')                    │
        └────────────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Dependencias de Infraestructura DNS

Para el correcto enrutamiento del correo, el servidor depende de los registros previamente declarados en [Tarea_4.1/db.dominio.local](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/db.dominio.local):
* **Registro MX (`Mail Exchanger`):** `IN MX 10 mail.empresa.test.` determina que todo correo dirigido a `@empresa.test` debe entregarse al host `mail.empresa.test`.
* **Registro A:** `mail IN A 192.168.10.30` resuelve el FQDN del MTA a la IP del servidor.
* **Registro TXT (SPF):** `IN TXT "v=spf1 mx -all"` política Sender Policy Framework que declara que únicamente los servidores listados en el registro MX tienen autorización para emitir correos del dominio, protegiendo contra spoofing.

---

## 3. Configuración y Análisis Detallado del MTA: Postfix

### 3.1. Parámetros Globales: [main.cf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/main.cf)

```text
myhostname = mail.empresa.test
mydomain = empresa.test
myorigin = $mydomain
mydestination = $myhostname, localhost.$mydomain, localhost, $mydomain
inet_interfaces = all
mynetworks = 127.0.0.0/8 [::1]/128
home_mailbox = Maildir/
smtpd_tls_cert_file = /etc/ssl/certs/mail.empresa.test.crt
smtpd_tls_key_file = /etc/ssl/private/mail.empresa.test.key
smtpd_tls_security_level = may
smtpd_tls_auth_only = yes
smtpd_relay_restrictions = permit_mynetworks, permit_sasl_authenticated, defer_unauth_destination
smtpd_sasl_type = dovecot
smtpd_sasl_path = private/auth
smtpd_sasl_auth_enable = yes
```

#### Análisis de Directivas:
* **`myhostname = mail.empresa.test` / `mydomain = empresa.test`**: FQDN del servidor de correo y dominio base corporativo.
* **`myorigin = $mydomain`**: Dominio que se anexa a los remitentes que no especifiquen dominio (e.g. `ana` -> `ana@empresa.test`).
* **`mydestination = ...`**: Lista de dominios que este Postfix considera locales y para los cuales entrega los mensajes en los buzones locales en lugar de reenviarlos.
* **`inet_interfaces = all`**: Enlaza el demonio a todas las interfaces para escuchar tráfico externo y local.
* **`mynetworks = 127.0.0.0/8 [::1]/128`**: **Medida anti Open-Relay crítica.** Solo el localhost es considerado red de confianza. Ningún cliente de la LAN puede enviar correo hacia el exterior sin autenticarse.
* **`home_mailbox = Maildir/`**: Reemplaza el anticuado formato monolítico `mbox` por `Maildir/`. Cada correo se almacena como un archivo individual dentro de la carpeta home del usuario, evitando bloqueos de archivo concurrentes y corrupción de datos.
* **`smtpd_tls_cert_file` y `smtpd_tls_key_file`**: Certificados SSL/TLS para cifrado en tránsito.
* **`smtpd_tls_security_level = may`**: Habilita STARTTLS oportunista para recepciones en puerto 25.
* **`smtpd_tls_auth_only = yes`**: Prohíbe terminantemente la transmisión de contraseñas SASL en texto claro; solo se admiten tras haber establecido una sesión cifrada TLS.
* **`smtpd_relay_restrictions = permit_mynetworks, permit_sasl_authenticated, defer_unauth_destination`**: Control de retransmisión estricto: permite el paso al servidor local, a usuarios autenticados por SASL, y difiere/rechaza cualquier intento de retransmisión hacia dominios no autorizados.
* **`smtpd_sasl_type = dovecot` y `smtpd_sasl_path = private/auth`**: Delega la verificación de credenciales a Dovecot a través de un socket UNIX interno, evitando duplicar bases de datos de usuarios.

---

### 3.2. Configuración de Servicios y Envío Seguro: [master.cf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/master.cf)

```text
submission inet n - y - - smtpd
  -o smtpd_tls_security_level=encrypt
  -o smtpd_sasl_auth_enable=yes
  -o smtpd_relay_restrictions=permit_sasl_authenticated,reject
```

#### Análisis del Bloque `submission` (Puerto 587):
* **`submission inet ... smtpd`**: Activa el puerto estandarizado RFC 6409 para el envío de clientes MUA hacia el servidor (Mail Submission).
* **`-o smtpd_tls_security_level=encrypt`**: A diferencia del puerto 25 (donde TLS es opcional para interoperar con internet), en el puerto 587 el cifrado TLS es **obligatorio**. Si el cliente no negocia STARTTLS, la conexión se cierra.
* **`-o smtpd_sasl_auth_enable=yes`**: Exige autenticación de usuario.
* **`-o smtpd_relay_restrictions=permit_sasl_authenticated,reject`**: Política de tolerancia cero: únicamente usuarios autenticados pueden despachar mensajes por este puerto; todo lo demás se rechaza de inmediato.

---

## 4. Configuración del MDA (Dovecot) y Gestión de Buzones

### 4.1. Configuración de Acceso IMAP y Autenticación: [dovecot.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/dovecot.conf)

```text
protocols = imap
mail_location = maildir:~/Maildir
ssl = required
ssl_cert = </etc/ssl/certs/mail.empresa.test.crt
ssl_key = </etc/ssl/private/mail.empresa.test.key
service auth {
  unix_listener /var/spool/postfix/private/auth {
    mode = 0660
    user = postfix
    group = postfix
  }
}
```

* **`protocols = imap`**: Activa el protocolo IMAP para permitir a los clientes gestionar carpetas y mantener el estado de los mensajes sincronizado en el servidor.
* **`mail_location = maildir:~/Maildir`**: Indica a Dovecot la ubicación y estructura del almacén de correos de cada usuario.
* **`ssl = required`**: Obliga el uso de SSL/TLS para cualquier consulta de correo (IMAPS en puerto 993).
* **`service auth { unix_listener ... }`**: Expone el socket de autenticación para que Postfix pueda consultar si un usuario y contraseña del sistema son válidos al enviar correo por submission.

---

### 4.2. Script de Aprovisionamiento de Buzones: [crear-buzon.sh](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/crear-buzon.sh)

```bash
#!/bin/sh
set -eu
umask 077
mkdir -p "$HOME/Maildir/cur" "$HOME/Maildir/new" "$HOME/Maildir/tmp"
printf '%s\n' "Buzón Maildir preparado para el usuario actual."
```

* **`set -eu`**: Finaliza inmediatamente si alguna instrucción falla o si se utilizan variables no definidas.
* **`umask 077`**: Asigna permisos octales estrictos `700` a las carpetas creadas, garantizando que **únicamente el propietario** pueda leer o escribir en sus correos (bloqueo total a otros usuarios locales).
* **Subdirectorios creados**:
  * `cur/`: Mensajes que ya han sido leídos o abiertos por el cliente.
  * `new/`: Mensajes recién entregados por Postfix que el usuario aún no visualiza.
  * `tmp/`: Mensajes en proceso de escritura atómica para prevenir lecturas parciales.

---

## 5. Trazabilidad de Correo en Logs: [logs/mail.log](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/logs/mail.log)

Registro real capturado durante la prueba de envío entre `ana@empresa.test` y `luis@empresa.test`:

```text
Nov 29 10:14:02 mail postfix/submission/smtpd[1420]: connect from cliente1.empresa.test[192.168.10.105]
Nov 29 10:14:02 mail postfix/submission/smtpd[1420]: Anonymous TLS connection established from cliente1.empresa.test[192.168.10.105]: TLSv1.3 with cipher TLS_AES_256_GCM_SHA384 (256/256 bits) key-exchange X25519 server-signature RSA-PSS (2048 bits)
Nov 29 10:14:03 mail postfix/submission/smtpd[1420]: 4XmB7z1L30z4k9a: client=cliente1.empresa.test[192.168.10.105], sasl_method=PLAIN, sasl_username=ana
Nov 29 10:14:03 mail postfix/cleanup[1425]: 4XmB7z1L30z4k9a: message-id=<20261129101402.1420.ana@empresa.test>
Nov 29 10:14:03 mail postfix/qmgr[1380]: 4XmB7z1L30z4k9a: from=<ana@empresa.test>, size=1240, nrcpt=1 (queue active)
Nov 29 10:14:03 mail postfix/local[1428]: 4XmB7z1L30z4k9a: to=<luis@empresa.test>, relay=local, delay=0.18, delays=0.12/0.01/0/0.05, dsn=2.0.0, status=sent (delivered to maildir: /home/luis/Maildir/)
Nov 29 10:14:03 mail postfix/qmgr[1380]: 4XmB7z1L30z4k9a: removed
Nov 29 10:14:04 mail postfix/submission/smtpd[1420]: disconnect from cliente1.empresa.test[192.168.10.105] ehlo=2 starttls=1 auth=1 mail=1 rcpt=1 data=1 quit=1 commands=8
Nov 29 10:15:20 mail dovecot: imap-login: Login: user=<luis>, method=PLAIN, rip=192.168.10.106, lip=192.168.10.30, mpid=1450, TLS, session=<Y1k2A78x4>
Nov 29 10:15:21 mail dovecot: imap(luis)<1450><Y1k2A78x4>: Disconnected: Logged out in=85 out=1420 deleted=0 expunged=0 trashed=0
```

### Análisis Forense de la Transacción:
1. **Negociación TLS (`10:14:02`):** El cliente de Ana se conecta al puerto 587. Postfix negocia una sesión segura mediante protocolo `TLSv1.3` con cifrado fuerte `AES-256-GCM`.
2. **Autenticación SASL (`10:14:03`):** Se valida la identidad del usuario `ana` a través del socket Dovecot.
3. **Generación de Queue ID (`10:14:03`):** El administrador de colas asigna el identificador único `4XmB7z1L30z4k9a` al mensaje.
4. **Entrega Local en Maildir (`10:14:03`):** El módulo `postfix/local` entrega el mensaje exitosamente (`status=sent`) en `/home/luis/Maildir/`, con código de diagnóstico `dsn=2.0.0`.
5. **Recuperación por IMAP (`10:15:20`):** El cliente de Luis se conecta mediante IMAPS (puerto 993) cifrado, inicia sesión con éxito (`imap-login: Login: user=<luis>`) y descarga el nuevo mensaje.

---

## 6. Procedimiento de Verificación en Servidor y Cliente

```bash
# 1. Comprobación estática de configuraciones
sudo postfix check
sudo postconf -n
sudo doveconf -n

# 2. Prueba manual de negociación TLS en Submission (587)
openssl s_client -starttls smtp -connect mail.empresa.test:587 -servername mail.empresa.test

# 3. Prueba manual de conexión IMAPS (993)
openssl s_client -connect mail.empresa.test:993 -servername mail.empresa.test

# 4. Monitoreo en tiempo real para demostración de video
sudo tail -f /var/log/mail.log
```

---

## 7. Automatización del Despliegue: `desplegar_correo.sh`

Para integrar y orquestar Postfix y Dovecot en un solo comando interactivo, se suministra el script [desplegar_correo.sh](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/desplegar_correo.sh).

### Funciones Principales del Script:
1. **Configuración Guiada de Dominio y Cuentas:** Pregunta FQDN del correo (`mail.empresa.test`), dominio base y credenciales para los usuarios de prueba (`ana` y `luis`).
2. **Generación Criptográfica:** Emite el certificado X.509 y clave privada RSA exclusiva para el servidor de correo.
3. **Aprovisionamiento Automático de Cuentas y Maildir:** Crea las cuentas del sistema operativo y ejecuta la creación de las subcarpetas `cur/`, `new/`, `tmp/` con permisos octales `700` (`umask 077`).
4. **Integración Atómica de Servicios:** Inyecta directivas en `/etc/postfix/main.cf`, habilita `submission` (puerto 587 TLS) en `master.cf`, ajusta Dovecot para autenticación SASL y almacenamiento Maildir, valida con `postfix check` y `doveconf -n`, y realiza una prueba de envío local con verificación de depósito en bandeja.
