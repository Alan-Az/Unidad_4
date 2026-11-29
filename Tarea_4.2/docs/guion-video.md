# Guion detallado: video 4.2

Presenta solo resultados realmente observados y mantén la cámara en la esquina inferior derecha.

## 1. Presentación y HTTPS

**Mostrar:** diagrama y navegador.

**Decir:** «En esta actividad implementé un sitio web con una página dinámica y una base de datos, además de servicios para transferir archivos. La dirección del sitio empieza con HTTPS porque la conexión utiliza TLS. Aquí abro el certificado para mostrar su nombre y sus datos. En el laboratorio, si el certificado es local, el cliente debe confiar en su emisor».

## 2. Virtual Host

**Mostrar:** empresa.conf.

**Decir:** «Un Virtual Host agrupa las reglas de un sitio. El primer bloque recibe HTTP y redirige al navegador a HTTPS. El segundo atiende el puerto 443. ServerName indica el nombre del sitio y DocumentRoot indica dónde se encuentran sus archivos. SSLEngine activa el cifrado y las siguientes rutas identifican el certificado y la clave privada. La clave privada no se publica».

## 3. Página dinámica y base de datos

**Mostrar:** schema.sql, index.php y navegador; oculta las credenciales.

**Decir:** «La tabla anuncios guarda los mensajes que se mostrarán en la página. En PHP, PDO abre la conexión con la base de datos. Las credenciales se toman del entorno para no escribirlas en el archivo del repositorio. SELECT pide los mensajes y foreach los recorre uno por uno. htmlspecialchars transforma los caracteres especiales para mostrarlos como texto. Si falla la conexión, el programa informa que el servicio no está disponible y evita mostrar detalles al visitante».

**Demostrar:** cambia un anuncio de prueba, recarga y muestra el dato actualizado.

## 4. FTP y SFTP

**Mostrar:** vsftpd.conf y sshd_config.fragment.

**Decir:** «FTP y SFTP son servicios diferentes. En vsftpd, anonymous_enable=NO rechaza acceso anónimo; local_enable permite cuentas locales y chroot_local_user limita su raíz. La plantilla FTP sin TLS solo se usa en la red aislada».

«SFTP funciona mediante SSH. Match Group selecciona las cuentas a las que aplican estas reglas. ChrootDirectory define la carpeta que verán como raíz. ForceCommand internal-sftp limita la sesión a transferencia de archivos. La carpeta raíz debe pertenecer a root y dentro hay una carpeta donde el usuario sí puede escribir».

## 5. Demostración

**Mostrar:** conexión SFTP, subida, descarga e intento de acceso a otra cuenta.

**Decir:** «Primero subo el archivo y muestro que aparece en el servidor. Después lo descargo y verifico el resultado. Por último intento entrar a la carpeta de otro usuario. Aquí se ve si el aislamiento se cumple. Termino mostrando el sitio, el certificado y las pruebas de transferencia que incluiré en el reporte».
