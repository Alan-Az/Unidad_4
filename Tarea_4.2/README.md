# Tarea 4.2: HTTPS y archivos

Plantillas para una red aislada Debian/Ubuntu: Apache, PHP con PDO MySQL, MariaDB, vsftpd y OpenSSH. No se ha desplegado ni probado este servicio. El servidor del ejemplo usa 192.168.10.20 y el DNS de la tarea 4.1 resuelve www.empresa.test a esa IP.

## Componentes

- `empresa.conf`: Virtual Host HTTP que redirige a HTTPS y sitio TLS en puerto 443. Crear un certificado local y proteger su clave privada; configurar confianza en el cliente o explicar la advertencia del navegador. No subir claves al repositorio.
- `schema.sql`: base y tabla de prueba. Su INSERT añade un registro cada vez que se ejecuta; úsalo una sola vez o limpia los datos de prueba manualmente.
- `public/index.php`: consulta la tabla con PDO y escapa el texto mostrado. Crear un usuario de base de datos limitado a SELECT y proporcionar `EMPRESA_DB_USER` y `EMPRESA_DB_PASSWORD` al proceso PHP de forma segura, sin subir credenciales. La forma de configurar el entorno depende de si se usa PHP-FPM o el módulo de Apache.
- `vsftpd.conf`: FTP con usuarios locales, anónimo deshabilitado y chroot. El FTP de esta plantilla no tiene TLS y solo sirve en red aislada. La raíz /srv/ftp/USUARIO no debe ser escribible por el usuario; crear dentro una carpeta escribible.
- `sshd_config.fragment`: configuración independiente de SFTP sobre SSH. Cada `/srv/sftp/USUARIO` debe pertenecer a root y no ser escribible por grupo u otros. Crear `uploads` dentro y asignar esa subcarpeta al usuario. La cuenta debe pertenecer a `sftpusers`. Revisar el home del usuario y la política de autenticación antes de activar.

## Verificaciones en el laboratorio

Instalar Apache con soporte TLS y PHP/PDO MySQL, MariaDB, vsftpd y OpenSSH desde los repositorios de la distribución. Configurar el nombre DNS, la base, el usuario de solo lectura y las rutas de los archivos. Activar el sitio y los módulos necesarios de Apache; integrar el fragmento SSH de forma compatible con la configuración existente. Revisar antes de reiniciar:

```bash
sudo apachectl configtest
sudo sshd -t
php -l public/index.php
```

Comprobar `https://www.empresa.test`, inspeccionar el certificado y verificar que el contenido procede de la tabla cambiando un dato de prueba y recargando la página. Comprobar FTP sin acceso anónimo en la red aislada. Con una cuenta SFTP autorizada, subir y descargar un archivo y tratar de acceder al directorio de otra cuenta. Registrar resultados reales y capturas; no asumir que la restricción funciona sin probarla.

## Guion del video

1. Presenta el diagrama: navegador, DNS, Apache/PHP, base de datos y SFTP; cámara abajo a la derecha.
2. Abre el sitio HTTPS y muestra el certificado. Explica que TLS protege la conexión y que el certificado local requiere confianza en el cliente.
3. Muestra `empresa.conf`: `ServerName` identifica el sitio, `DocumentRoot` su carpeta y las directivas SSL sus archivos de certificado.
4. Explica `index.php`: PDO abre la conexión, SELECT solicita los anuncios y `htmlspecialchars` muestra cada resultado como texto seguro. Cambia un anuncio de prueba y recarga la página para demostrar la base de datos. Nunca muestres contraseñas.
5. Muestra `vsftpd.conf`: anónimo desactivado, usuarios locales y chroot. Explica que FTP y SFTP son servicios diferentes.
6. Muestra el fragmento SSH: `Match Group` selecciona usuarios, `ChrootDirectory` limita su raíz e `internal-sftp` ejecuta el servicio de archivos.
7. Inicia sesión por SFTP, sube, descarga y prueba el acceso a la carpeta de otro usuario. Muestra el resultado de cada operación.
8. Cierra con las evidencias observadas y añade capturas reales al PDF de la tarea.
