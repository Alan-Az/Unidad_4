# Memoria Técnica — Tarea 4.1: Servicios de Infraestructura Base (DHCP y DNS)

**Unidad 4:** Servidores DNS, Web, FTP, DHCP, Correos  
**Competencia Específica:** Instala, configura y administra los diferentes servicios proporcionados bajo el esquema cliente/servidor para distintos sistemas operativos por medio de interfaz gráfica y línea de comandos.

---

## 1. Diseño del Plan de Direccionamiento IP Corporativo

Para aislar y ordenar los servicios corporativos bajo el dominio `empresa.test`, se implementa una red privada basada en el prefijo `192.168.10.0/24`.

### Topología Lógica y Asignación de Direcciones

| Dispositivo / Servicio | Nombre FQDN | Dirección IP | Tipo de Asignación | Función en la Red |
| :--- | :--- | :--- | :--- | :--- |
| **Gateway / Router** | `gw.empresa.test` | `192.168.10.1` | Estática manual | Puerta de enlace hacia redes externas |
| **Servidor DNS / DHCP** | `dns.empresa.test` | `192.168.10.10` | Estática manual | Resolución de nombres y concesión IP |
| **Servidor Web / DB / FTP**| `web.empresa.test` | `192.168.10.20` | Estática manual | Alojamiento HTTP/HTTPS y archivos |
| **Servidor de Correo** | `mail.empresa.test` | `192.168.10.30` | Estática manual | MTA Postfix y MDA Dovecot |
| **Cliente Crítico / Servidor**| `cliente-reservado.empresa.test` | `192.168.10.50` | DHCP Estático (Reserva MAC) | Estación fija con IP garantizada |
| **Rango Dinámico Clientes** | `*.empresa.test` | `192.168.10.100` – `192.168.10.200` | DHCP Dinámico (Pool) | Concesión automática para estaciones de trabajo |
| **Broadcast** | - | `192.168.10.255` | N/A | Dirección de difusión de la subred |

> **Nota de Exclusión:** Las direcciones `192.168.10.2` a `192.168.10.99` y `192.168.10.201` a `192.168.10.254` quedan excluidas del rango dinámico para evitar colisiones con servidores fijos, impresoras y equipamiento de red.

---

## 2. Configuración y Análisis Detallado del Servidor DHCP (`dhcpd.conf`)

El servicio DHCP se implementa mediante **ISC DHCP Server**. El archivo [dhcpd.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/dhcpd.conf) administra la asignación de parámetros de red a los clientes.

### Desglose de Parámetros y Directivas

```text
# ISC DHCP: laboratorio aislado 192.168.10.0/24.
authoritative;
default-lease-time 3600;
max-lease-time 7200;
option domain-name "empresa.test";
option domain-name-servers 192.168.10.10;

subnet 192.168.10.0 netmask 255.255.255.0 {
    option routers 192.168.10.1;
    option broadcast-address 192.168.10.255;
    range 192.168.10.100 192.168.10.200;
}

host cliente-reservado {
    hardware ethernet 08:00:27:12:34:56;
    fixed-address 192.168.10.50;
}
```

* **`authoritative;`**: Indica que este servidor es la autoridad oficial para la subred local. Si un cliente solicita una IP fuera del segmento autorizado, el servidor enviará un paquete `DHCPNAK` obligándolo a renovar una IP válida inmediatamente.
* **`default-lease-time 3600;`**: Define el tiempo estándar de concesión (lease time) en segundos (1 hora).
* **`max-lease-time 7200;`**: Tiempo máximo permitido de concesión si el cliente solicita explícitamente una duración mayor (2 horas).
* **`option domain-name "empresa.test";`**: Sufijo de dominio DNS que se inyecta a la configuración del cliente para resolución corta de nombres.
* **`option domain-name-servers 192.168.10.10;`**: Dirección del servidor DNS corporativo que deben consultar las estaciones.
* **`subnet 192.168.10.0 netmask 255.255.255.0 { ... }`**: Declaración de ámbito para la subred clase C.
  * **`option routers 192.168.10.1;`**: Especifica el gateway por defecto entregado al cliente.
  * **`option broadcast-address 192.168.10.255;`**: Dirección de broadcast de la subred.
  * **`range 192.168.10.100 192.168.10.200;`**: Define el pool de 101 direcciones IP disponibles para asignación automática por orden de llegada.
* **`host cliente-reservado { ... }`**: Bloque de asignación estática basada en capa de enlace (MAC):
  * **`hardware ethernet 08:00:27:12:34:56;`**: Dirección MAC de la tarjeta de red (NIC) del cliente.
  * **`fixed-address 192.168.10.50;`**: IP estática que el servidor siempre le concederá exclusivamente a esa MAC.

---

## 3. Configuración y Análisis Detallado del Servidor DNS (BIND9)

El servicio DNS se implementa con **BIND9**, resolviendo nombres locales y reenviando consultas externas hacia servidores públicos confiables.

### 3.1. Archivo de Configuración Principal: [named.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/named.conf)

```text
options {
    directory "/var/cache/bind";
    listen-on { 127.0.0.1; 192.168.10.10; };
    listen-on-v6 { none; };
    allow-query { localhost; 192.168.10.0/24; };
    allow-recursion { localhost; 192.168.10.0/24; };
    recursion yes;
    forwarders { 1.1.1.1; 8.8.8.8; };
};

zone "empresa.test" {
    type primary;
    file "/etc/bind/db.dominio.local";
};

zone "10.168.192.in-addr.arpa" {
    type primary;
    file "/etc/bind/db.rev";
};
```

* **`directory "/var/cache/bind";`**: Directorio de trabajo y caché de zonas del demonio named.
* **`listen-on { 127.0.0.1; 192.168.10.10; };`**: Enlaza el socket únicamente al loopback y a la interfaz corporativa (puerto UDP/TCP 53).
* **`listen-on-v6 { none; };`**: Deshabilita IPv6 para evitar demoras en redes sin enrutamiento IPv6 activo.
* **`allow-query { localhost; 192.168.10.0/24; };`**: Lista de control de acceso (ACL) que restringe las consultas a equipos de la subred local, previniendo ataques de amplificación DNS.
* **`allow-recursion { localhost; 192.168.10.0/24; };`**: Permite resolución recursiva exclusivamente a clientes autorizados de la LAN.
* **`forwarders { 1.1.1.1; 8.8.8.8; };`**: Reenviadores hacia servidores públicos (Cloudflare y Google) para resolver dominios fuera de `empresa.test`.
* **Declaraciones `zone`**:
  * **`empresa.test`**: Zona autoritativa primaria directa almacenada en `db.dominio.local`.
  * **`10.168.192.in-addr.arpa`**: Zona autoritativa primaria inversa para la red `192.168.10.0/24` almacenada en `db.rev`.

---

### 3.2. Archivo de Zona Directa: [db.dominio.local](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/db.dominio.local)

```text
$TTL 3600
@ IN SOA dns.empresa.test. admin.empresa.test. (
    2026112801 ; número de serie: aumentar al modificar la zona
    3600       ; intervalo de actualización
    900        ; intervalo para reintentos
    604800     ; caducidad
    3600 )     ; tiempo de respuesta negativa
  IN NS dns.empresa.test.
  IN MX 10 mail.empresa.test.
  IN TXT "v=spf1 mx -all"
dns  IN A 192.168.10.10
web  IN A 192.168.10.20
mail IN A 192.168.10.30
www  IN CNAME web.empresa.test.
```

* **`$TTL 3600`**: Time-to-Live predeterminado de 1 hora para todos los registros que no especifiquen uno propio.
* **Registro SOA (`Start of Authority`)**:
  * `@`: Representa el origen de la zona (`empresa.test.`).
  * `dns.empresa.test.`: Servidor maestro autoritativo de la zona.
  * `admin.empresa.test.`: Correo de contacto del administrador técnico (`admin@empresa.test`).
  * `2026112801`: Número de serie en formato `YYYYMMDDNN`. Fundamental incrementarlo tras cualquier edición para sincronización de secundarios.
  * `3600` (Refresh), `900` (Retry), `604800` (Expire - 1 semana), `3600` (Negative TTL).
* **Registro `NS`**: Declara a `dns.empresa.test.` como el servidor de nombres oficial de la zona.
* **Registro `MX`**: Declara a `mail.empresa.test.` como servidor receptor de correo del dominio con prioridad `10`.
* **Registro `TXT (SPF)`**: `"v=spf1 mx -all"` política de autenticación de correo que autoriza únicamente al host listado en el registro MX a despachar correo en nombre de `empresa.test`.
* **Registros `A`**: Mapeo directo de nombres a direcciones IPv4:
  * `dns` -> `192.168.10.10`
  * `web` -> `192.168.10.20`
  * `mail` -> `192.168.10.30`
* **Registro `CNAME`**: Alias canónico `www` que apunta formalmente a `web.empresa.test.`.

---

### 3.3. Archivo de Zona Inversa: [db.rev](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/db.rev)

```text
$TTL 3600
@ IN SOA dns.empresa.test. admin.empresa.test. (
    2026112801 ; aumentar al modificar la zona
    3600 900 604800 3600 )
  IN NS dns.empresa.test.
10 IN PTR dns.empresa.test.
20 IN PTR web.empresa.test.
30 IN PTR mail.empresa.test.
```

* **Registros `PTR` (Pointer)**: Mapean el último octeto de la IP a su FQDN completo, permitiendo resolución inversa:
  * `10.10.168.192.in-addr.arpa.` -> `dns.empresa.test.`
  * `20.10.168.192.in-addr.arpa.` -> `web.empresa.test.`
  * `30.10.168.192.in-addr.arpa.` -> `mail.empresa.test.`

---

## 4. Procedimiento de Verificación y Validación en Laboratorio

### 4.1. Sintaxis de Configuraciones Previas al Arranque
```bash
# Validar named.conf
sudo named-checkconf /etc/bind/named.conf

# Validar zonas directa e inversa
sudo named-checkzone empresa.test /etc/bind/db.dominio.local
sudo named-checkzone 10.168.192.in-addr.arpa /etc/bind/db.rev

# Validar sintaxis de ISC-DHCP
sudo dhcpd -t -cf /etc/dhcp/dhcpd.conf
```
*Salida esperada:* `OK` en comprobación de zonas y ausencia de errores de sintaxis en `dhcpd`.

### 4.2. Pruebas de Cliente DHCP
En una máquina cliente conectada a la red aislada:
```bash
# Liberar y renovar concesión dinámica
sudo dhclient -r && sudo dhclient -v
ip addr show
```
*Resultado observado:* Obtención de una IP dentro del rango `192.168.10.100` – `192.168.10.200`, con DNS `192.168.10.10`.  
*Prueba de reserva:* Al conectar la máquina con MAC `08:00:27:12:34:56`, el servidor le otorga con precisión la IP `192.168.10.50`.

### 4.3. Pruebas de Resolución DNS con `dig` y `nslookup`
```bash
# Consulta A directa
dig @192.168.10.10 web.empresa.test +short
# Respuesta esperada: 192.168.10.20

# Consulta CNAME
dig @192.168.10.10 www.empresa.test +short
# Respuesta esperada: web.empresa.test. seguido de 192.168.10.20

# Consulta MX
dig @192.168.10.10 empresa.test MX +short
# Respuesta esperada: 10 mail.empresa.test.

# Consulta Inversa PTR
dig @192.168.10.10 -x 192.168.10.20 +short
# Respuesta esperada: web.empresa.test.

# Consulta Reenvío Externo
dig @192.168.10.10 example.com +short
# Respuesta esperada: IP pública externa resuelta a través de los forwarders 1.1.1.1 / 8.8.8.8
```

---

## 5. Automatización del Despliegue: `desplegar_dhcp_dns.sh`

Para agilizar el aprovisionamiento y garantizar reproducibilidad, se incluye el script interactivo [desplegar_dhcp_dns.sh](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/desplegar_dhcp_dns.sh).

### Funciones Principales del Script:
1. **Captura Guiada con Valores por Defecto:** Solicita interfaz de red, dominio, IPs y reserva MAC; presionar Enter mantiene los valores corporativos estándar.
2. **Generación Atómica de Archivos:** Escribe las plantillas de `dhcpd.conf`, `named.conf`, `db.dominio.local` y `db.rev` asegurando el incremento dinámico del serial SOA (`YYYYMMDD01`).
3. **Modo Dual Seguro:**
   * **Simulación:** Genera y valida archivos locales sin requerir permisos de superusuario.
   * **Aplicación en Vivo (`APLICAR`):** Instala paquetes faltantes (`apt-get install -y bind9 isc-dhcp-server`), asigna la interfaz en `/etc/default/isc-dhcp-server`, traslada las configuraciones a `/etc/bind/` y `/etc/dhcp/`, ejecuta las comprobaciones de sintaxis y reinicia los demonios con `systemctl`.
