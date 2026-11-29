# Reporte Técnico — Tarea 4.2: Stack Web Seguro (HTTPS) y Transferencia de Archivos (FTP/SFTP)

**Unidad 4:** Servidores DNS, Web, FTP, DHCP, Correos  
**Competencia Específica:** Instala, configura y administra los diferentes servicios proporcionados bajo el esquema cliente/servidor para distintos sistemas operativos por medio de interfaz gráfica y línea de comandos.

---

## 1. Topología del Stack y Arquitectura de Servicios

Se despliega un entorno cliente/servidor multicapa sobre el host `192.168.10.20` (`web.empresa.test` / `www.empresa.test`), asegurando la separación de privilegios y el confinamiento de usuarios.

```text
                                  [ Cliente Web / SFTP ]
                                             │
                 ┌───────────────────────────┴───────────────────────────┐
                 │ (Puerto 80 HTTP)                                      │ (Puerto 22 SSH)
                 ▼                                                       ▼
        ┌──────────────────┐                                   ┌──────────────────┐
        │  Apache HTTP     │                                   │  OpenSSH Server  │
        │  (Redirect 301)  │                                   │  (internal-sftp) │
        └────────┬─────────┘                                   └────────┬─────────┘
                 │ (Puerto 443 HTTPS)                                   │
                 ▼                                                       ▼
        ┌──────────────────┐                                   ┌──────────────────┐
        │  Apache TLS      │                                   │  Chroot Jail     │
        │  VirtualHost 443 │                                   │  /srv/sftp/user  │
        └────────┬─────────┘                                   └──────────────────┘
                 │
                 ▼
        ┌──────────────────┐             ┌──────────────────┐
        │  PHP 8.x Engine  │ ──(PDO)───> │  MariaDB 10.x    │
        │  (index.php)     │             │  (DB: empresa)   │
        └──────────────────┘             └──────────────────┘
```

---

## 2. Implementación de Servidor Web Seguro (Apache HTTPS)

### 2.1. Configuración de Virtual Hosts: [empresa.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/empresa.conf)

```apache
<VirtualHost *:80>
    ServerName www.empresa.test
    Redirect permanent / https://www.empresa.test/
</VirtualHost>

<VirtualHost *:443>
    ServerName www.empresa.test
    DocumentRoot /var/www/empresa/public
    SSLEngine on
    SSLCertificateFile /etc/ssl/certs/empresa.crt
    SSLCertificateKeyFile /etc/ssl/private/empresa.key
    <Directory /var/www/empresa/public>
        Require all granted
    </Directory>
</VirtualHost>
```

#### Análisis de Directivas:
* **`<VirtualHost *:80>`**: Bloque receptor para tráfico HTTP no cifrado en el puerto estándar 80.
  * **`Redirect permanent / https://www.empresa.test/`**: Implementa una redirección HTTP 301 (Moved Permanently), forzando a navegadores y clientes a utilizar HTTPS inmediatamente, mitigando ataques de degradación de protocolo (SSL Stripping).
* **`<VirtualHost *:443>`**: Bloque para tráfico seguro SSL/TLS en el puerto 443.
  * **`ServerName www.empresa.test`**: Define el FQDN del Virtual Host correspondiente al certificado digital.
  * **`DocumentRoot /var/www/empresa/public`**: Raíz del sistema de archivos donde residen los recursos web públicos, aislando archivos sensibles fuera del alcance directo del servidor HTTP.
  * **`SSLEngine on`**: Activa el subsistema criptográfico mod_ssl.
  * **`SSLCertificateFile /etc/ssl/certs/empresa.crt`**: Ruta al certificado público X.509.
  * **`SSLCertificateKeyFile /etc/ssl/private/empresa.key`**: Ruta a la clave privada RSA asociada (protegida con permisos estrictos `chmod 600`).
  * **`<Directory /var/www/empresa/public>`**: Otorga permisos explícitos de acceso (`Require all granted`) al directorio público.

### 2.2. Generación del Certificado SSL/TLS con OpenSSL
Para el entorno corporativo aislado, se genera un certificado autofirmado con Subject Alternative Name (SAN):
```bash
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/ssl/private/empresa.key \
    -out /etc/ssl/certs/empresa.crt \
    -subj "/C=MX/ST=NL/L=Monterrey/O=Empresa/CN=www.empresa.test" \
    -addext "subjectAltName=DNS:www.empresa.test,DNS:web.empresa.test,IP:192.168.10.20"
sudo chmod 600 /etc/ssl/private/empresa.key
```

---

## 3. Capa de Base de Datos y Backend Dinámico (PHP + MariaDB)

### 3.1. Estructura de Datos: [schema.sql](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/schema.sql)
```sql
CREATE DATABASE IF NOT EXISTS empresa CHARACTER SET utf8mb4;
USE empresa;
CREATE TABLE IF NOT EXISTS anuncios (
    id INT PRIMARY KEY AUTO_INCREMENT,
    mensaje VARCHAR(200) NOT NULL
);
INSERT INTO anuncios (mensaje) VALUES ("Servicios de red disponibles");
```
* Codificación `utf8mb4` para soporte internacional completo de caracteres.
* Principio de privilegio mínimo: La aplicación web utiliza un usuario dedicado de MariaDB con privilegios restringidos exclusivamente a `SELECT`:
  ```sql
  CREATE USER 'webuser'@'127.0.0.1' IDENTIFIED BY 'PasswordSegura123!';
  GRANT SELECT ON empresa.anuncios TO 'webuser'@'127.0.0.1';
  FLUSH PRIVILEGES;
  ```

### 3.2. Aplicación Backend Segura: [public/index.php](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/public/index.php)
```php
<?php
try {
    $db = new PDO(
        "mysql:host=127.0.0.1;dbname=empresa;charset=utf8mb4",
        getenv("EMPRESA_DB_USER"),
        getenv("EMPRESA_DB_PASSWORD"),
        [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]
    );
    $anuncios = $db->query("SELECT mensaje FROM anuncios ORDER BY id")->fetchAll(PDO::FETCH_COLUMN);
} catch (PDOException $error) {
    http_response_code(503);
    error_log("No se pudo consultar la base de datos: " . $error->getMessage());
    exit("Servicio temporalmente no disponible.");
}
?>
<!doctype html>
<html lang="es"><head><meta charset="utf-8"><title>Empresa</title></head>
<body><h1>Servicios de la empresa</h1><ul>
<?php foreach ($anuncios as $anuncio): ?>
<li><?= htmlspecialchars($anuncio, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') ?></li>
<?php endforeach; ?>
</ul></body></html>
```
#### Características de Seguridad Implementadas:
1. **Conexión Abstraída por Variables de Entorno (`getenv`):** Evita la fuga de credenciales en el control de versiones.
2. **Manejo Seguro de Excepciones:** En caso de caída de la base de datos, no se expone el stack trace ni datos de conexión al cliente; se devuelve un código HTTP `503 Service Unavailable` y se registra el error técnico en el log interno (`error_log`).
3. **Mitigación de Cross-Site Scripting (XSS):** Los datos se filtran en la salida con `htmlspecialchars($anuncio, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8')`, neutralizando comillas, ampersands y tags HTML inyectados en la base de datos.

---

## 4. Servidor de Archivos: FTP y SFTP con Enjaulamiento (Chroot Jail)

### 4.1. Servidor FTP: [vsftpd.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/vsftpd.conf)
```text
listen=YES
listen_ipv6=NO
anonymous_enable=NO
local_enable=YES
write_enable=YES
chroot_local_user=YES
allow_writeable_chroot=NO
local_root=/srv/ftp/$USER
user_sub_token=$USER
```
* **`anonymous_enable=NO`**: Prohíbe conexiones anónimas no autenticadas.
* **`local_enable=YES`**: Permite inicio de sesión a usuarios registrados en el sistema operativo (`/etc/passwd`).
* **`write_enable=YES`**: Habilita comandos de escritura (subida, borrado, creación de directorios).
* **`chroot_local_user=YES`**: Enjaula automáticamente a los usuarios locales dentro de su directorio raíz, impidiendo recorrer la jerarquía del sistema operativo (`/etc`, `/bin`, etc.).
* **`allow_writeable_chroot=NO`**: Medida de seguridad crítica contra vulnerabilidades de desbordamiento en vsftpd; el directorio raíz del usuario **no debe tener permisos de escritura** para el propio usuario.
* **`local_root=/srv/ftp/$USER` y `user_sub_token=$USER`**: Aísla a cada usuario en una carpeta específica dentro de `/srv/ftp/`.

### 4.2. Servidor Seguro SFTP: [sshd_config.fragment](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/sshd_config.fragment)
A diferencia de FTP clásico (texto claro), SFTP opera sobre el canal criptográfico de SSH (puerto 22):
```text
Match Group sftpusers
    ChrootDirectory /srv/sftp/%u
    ForceCommand internal-sftp
    DisableForwarding yes
```
* **`Match Group sftpusers`**: Aplica las restricciones únicamente a los miembros del grupo `sftpusers`.
* **`ChrootDirectory /srv/sftp/%u`**: Confinamiento estricto a nivel de kernel mediante `chroot`. OpenSSH exige que este directorio sea propiedad de `root:root` y tenga permisos `755` (no escribible por el usuario).
* **`ForceCommand internal-sftp`**: Bloquea el acceso a un shell interactivo (Bash/sh). El usuario únicamente puede ejecutar transferencias de archivos mediante el subsistema SFTP integrado.
* **`DisableForwarding yes`**: Deshabilita el reenvío de puertos TCP, X11 y tunelado, cerrando vectores de evasión perimetral.

#### Configuración de Permisos en Sistema de Archivos para SFTP:
```bash
# Crear grupo y usuario
sudo groupadd sftpusers
sudo useradd -g sftpusers -s /usr/sbin/nologin -d /upload usuario1
sudo passwd usuario1

# Preparar jaula chroot
sudo mkdir -p /srv/sftp/usuario1/uploads
sudo chown root:root /srv/sftp/usuario1
sudo chmod 755 /srv/sftp/usuario1
sudo chown usuario1:sftpusers /srv/sftp/usuario1/uploads
sudo chmod 700 /srv/sftp/usuario1/uploads
```

---

## 5. Pruebas y Validación en Laboratorio

### 5.1. Validación de Sintaxis
```bash
sudo apachectl configtest   # Salida esperada: Syntax OK
sudo sshd -t                # Salida esperada: Sin errores
php -l public/index.php     # Salida esperada: No syntax errors detected
```

### 5.2. Validación de Conectividad HTTP / HTTPS
```bash
# Probar redirección HTTP -> HTTPS
curl -I http://www.empresa.test
# Respuesta esperada: HTTP/1.1 301 Moved Permanently -> Location: https://www.empresa.test/

# Probar conexión segura HTTPS y contenido dinámico
curl -k https://www.empresa.test
# Respuesta esperada: Código HTML 200 con el anuncio extraído de MariaDB
```

### 5.3. Validación de SFTP y Aislamiento Chroot
```bash
# Subir archivo al directorio autorizado
sftp usuario1@192.168.10.20
sftp> cd uploads
sftp> put prueba.txt
sftp> ls -la
# Salida esperada: Carga exitosa en /uploads

# Intentar escapar de la jaula chroot
sftp> cd /etc
# Salida esperada: Fallo (la raíz / visible es /srv/sftp/usuario1, no existe /etc del host)
```

---

## 6. Automatización del Despliegue: `desplegar_web_sftp.sh`

Para automatizar la instalación de dependencias, emisión de certificados y aseguramiento de carpetas, se proporciona [desplegar_web_sftp.sh](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/desplegar_web_sftp.sh).

### Funciones Principales del Script:
1. **Asistente de Entrada:** Solicita el dominio web, DocumentRoot, credenciales MariaDB y credenciales para el usuario SFTP enjaulado.
2. **Generación Criptográfica y DB:** Emite certificados X.509 autofirmados con extensión SAN, crea la base de datos MariaDB y asigna usuario con privilegio exclusivo de `SELECT`.
3. **Despliegue y Aislamiento Chroot:** Configura Apache con módulos `ssl` y `rewrite`, genera la jerarquía de permisos estrictos para OpenSSH SFTP (`root:root 755` sobre la jaula y `usuario:grupo 700` sobre `uploads/`), valida sintaxis con `apachectl configtest` y arranca servicios.
