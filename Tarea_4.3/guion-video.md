# Guion detallado: video 4.3

Presenta solo pruebas realmente realizadas y mantiene la cámara en la esquina inferior derecha.

## 1. Introducción

**Mostrar:** diagrama de mensajería.

**Decir:** «Mostraré el recorrido de un correo desde Ana hasta Luis. SMTP transporta el mensaje. Postfix lo procesa y lo entrega al buzón. Dovecot permite que Luis consulte su buzón mediante IMAP. TLS protege las conexiones configuradas para utilizarlo».

## 2. DNS

**Mostrar:** zona DNS y consultas A, MX y TXT.

**Decir:** «El registro A relaciona mail.empresa.test con la dirección del servidor. MX dice qué servidor recibe el correo del dominio. El registro TXT contiene SPF, que describe qué servidores están autorizados para enviar correo en nombre del dominio. El SPF es un ejemplo y debe adaptarse a los emisores reales».

## 3. Postfix y Dovecot

**Mostrar:** fragmentos main.cf, master.cf y dovecot.conf sin mostrar claves ni contraseñas.

**Decir:** «En main.cf, myhostname identifica el servidor y mydomain el dominio. Mydestination indica qué dominios se entregan localmente. Home_mailbox señala el formato Maildir. Las rutas TLS señalan el certificado y la clave privada. La restricción de retransmisión evita aceptar libremente correo de terceros y smtpd_tls_auth_only exige cifrado antes de autenticar».

«En master.cf, submission define el servicio que usan los clientes para enviar. Este bloque exige TLS y autenticación. En Dovecot, protocols habilita IMAP y mail_location indica dónde están los mensajes. Las rutas del certificado configuran TLS; el bloque de autenticación permite que Postfix consulte a Dovecot mediante un socket local. Estos son fragmentos que se integran con los archivos completos de la distribución».

## 4. Envío y seguimiento

**Mostrar:** registro de correo en tiempo real, cliente de Ana y cliente de Luis.

**Decir:** «Abro el registro antes del envío para observar lo que sucede. Envío un mensaje con un asunto reconocible. En la terminal busco el identificador del mensaje y señalo su estado de entrega. Después entro a la bandeja de Luis por IMAP y abro el mensaje. Comparo el asunto con el que envié para mostrar que se trata del mismo correo».

**Cierre:** «La prueba reúne envío, registro de entrega y recepción. Las capturas reales y el diagrama se incluyen en el PDF».
