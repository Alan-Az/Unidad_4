# Tarea 4.1: DHCP y DNS

Laboratorio propuesto para Debian/Ubuntu con ISC DHCP y BIND9. Es una plantilla: no se han instalado ni iniciado servicios y no existen capturas reales. Usar una red virtual **aislada**: un segundo DHCP en una red compartida puede interferir con otros equipos.

## Plan de red

```text
                                ┌──────────────────────────────────────────────────┐
                                │        ☁️ NUBE INTERNET PÚBLICA / WAN             │
                                │   DNS Reenviadores: 1.1.1.1 (CF) y 8.8.8.8 (Google) │
                                └────────────────────────┬─────────────────────────┘
                                                         │
                                                         ▼
                                ┌──────────────────────────────────────────────────┐
                                │          🛡️ GATEWAY / ROUTER CORPORATIVO          │
                                │                 IP: 192.168.10.1                 │
                                │         Enrutamiento NAT & Salida a Internet     │
                                └────────────────────────┬─────────────────────────┘
                                                         │
═════════════════════════════════════════════════════════╪═════════════════════════════════════════════════════════
   SUBRED PRIVADA: 192.168.10.0/24                       │                     DOMINIO: empresa.test
═════════════════════════════════════════════════════════╪═════════════════════════════════════════════════════════
                                                         ▼
                                ┌──────────────────────────────────────────────────┐
                                │     🔄 SWITCH PRINCIPAL DE DISTRIBUCIÓN LAN      │
                                └────┬───────────┬───────────┬───────────┬─────────┘
                                     │           │           │           │
       ┌─────────────────────────────┼───────────┴───────────┼───────────┴─────────────────────────────┐
       │                             │                       │                                         │
       ▼                             ▼                       ▼                                         ▼
┌────────────────────────┐┌────────────────────────┐┌────────────────────────┐┌──────────────────────────────────────┐
│  dns.empresa.test      ││  web.empresa.test      ││  mail.empresa.test     ││ ⚠️ EXCLUSIÓN DINÁMICA (Infra):       │
│  IP: 192.168.10.10     ││  IP: 192.168.10.20     ││  IP: 192.168.10.30     ││ • 192.168.10.2 a .99 (Servidores)    │
│  [ESTÁTICA MANUAL]     ││  [ESTÁTICA MANUAL]     ││  [ESTÁTICA MANUAL]     ││ • 192.168.10.201 a .254 (Expansión)   │
├────────────────────────┤├────────────────────────┤├────────────────────────┤├──────────────────────────────────────┤
│ • BIND9 (UDP/TCP 53)   ││ • Apache (80/443 TLS)  ││ • Postfix MTA (25/587) ││ 🔒 RESERVA MAC (DHCP Fijo):          │
│ • ISC-DHCP (UDP 67/68) ││ • MariaDB (TCP 3306)   ││ • Dovecot MDA (993)    ││ • cliente-reservado.empresa.test     │
│ • Zonas: directa & rev ││ • vsftpd / SFTP (21/22)││ • Registro MX (prio 10)││ • MAC: 08:00:27:12:34:56             │
│ • Autoridad de red LAN ││ • CNAME: www           ││ • Registro SPF (TXT)   ││ • IP Asignada: 192.168.10.50         │
└────────────────────────┘└────────────────────────┘└────────────────────────┘├──────────────────────────────────────┤
                                                                              │ 💻 POOL DINÁMICO CLIENTES:           │
                                                                              │ • Rango: 192.168.10.100 a .200       │
                                                                              │ • 101 Direcciones automáticas        │
                                                                              │ • Lease: 3600s def / 7200s max       │
                                                                              └──────────────────────────────────────┘
```

| Elemento | Dirección |
|---|---|
| Red | 192.168.10.0/24 |
| Puerta de enlace, si existe | 192.168.10.1 |
| DHCP y DNS | 192.168.10.10 |
| Web | 192.168.10.20 |
| Correo | 192.168.10.30 |
| Cliente reservado | 192.168.10.50 |
| Rango dinámico | 192.168.10.100–192.168.10.200 |
| Dominio | empresa.test |

Las IP fuera del rango dinámico quedan excluidas del reparto automático; registrar las asignaciones manuales para evitar duplicados. La puerta de enlace solo debe anunciarse si realmente existe. El dominio .test evita los posibles conflictos de .local con mDNS; el nombre db.dominio.local se conserva por ser el solicitado para el archivo.

## Archivos y conceptos

- `dhcpd.conf`: define la red, el rango, el DNS entregado al cliente, concesiones de una y dos horas, y una reserva. Cambia la MAC del ejemplo por la del cliente real.
- `named.conf`: servidor local, restricciones de consulta y recursión a la red del laboratorio, reenviadores y rutas de las dos zonas. Ajusta las rutas a tu distribución; respalda la configuración existente antes de integrarla.
- `db.dominio.local`: zona directa. A asigna una IPv4 a un nombre; CNAME es un alias; MX indica el receptor de correo; TXT incluye SPF de ejemplo.
- `db.rev`: zona inversa. PTR relaciona una dirección con un nombre. Incrementa el número de serie al modificar una zona.

## Instalación y comprobación

En un servidor Debian/Ubuntu de pruebas, asigna previamente la IP fija 192.168.10.10 en la interfaz de la red aislada. Identifica su nombre con `ip -br address`. Instala los paquetes `bind9`, `bind9-utils`, `isc-dhcp-server` y `dnsutils` según los repositorios y versión del sistema. Configura ISC DHCP para escuchar solo en esa interfaz; en Debian suele hacerse mediante `INTERFACESv4` en `/etc/default/isc-dhcp-server`. Comprueba las rutas de la configuración existente antes de copiar o integrar los archivos; no sustituyas archivos de producción a ciegas.

Validaciones previas al arranque, una vez instalados y situados los archivos en las rutas indicadas:

```bash
sudo named-checkconf /etc/bind/named.conf
sudo named-checkzone empresa.test /etc/bind/db.dominio.local
sudo named-checkzone 10.168.192.in-addr.arpa /etc/bind/db.rev
sudo dhcpd -t -cf /etc/dhcp/dhcpd.conf
```

Luego inicia o reinicia los servicios con `systemctl`, comprueba su estado y examina el registro del sistema si aparece algún error. La configuración real de BIND puede incluir otros archivos y rutas propios de la distribución: integra estas directivas de forma compatible en lugar de reemplazarla sin revisar.

Desde un cliente de esa red, pide una dirección mediante su gestor de red y comprueba IP, puerta de enlace y DNS. Renueva la concesión y toma una captura donde se vea una IP entre .100 y .200. Para la reserva, configura la MAC real, reinicia o recarga DHCP, renueva la concesión del dispositivo y comprueba que obtiene .50. Si el cliente usa una MAC aleatoria, configura su interfaz de manera que utilice la MAC registrada durante la prueba.

```bash
dig @192.168.10.10 web.empresa.test A +short
dig @192.168.10.10 www.empresa.test CNAME +short
dig @192.168.10.10 empresa.test MX +short
dig @192.168.10.10 -x 192.168.10.20 +short
dig @192.168.10.10 example.com A
```

Resultados esperados: respectivamente 192.168.10.20, web.empresa.test., mail.empresa.test. con prioridad 10, web.empresa.test. y una respuesta externa si existe acceso a los reenviadores. No confundir un resultado esperado con uno observado.

## Guion para el video

1. **Presentación y diagrama.** «DHCP entrega direcciones automáticamente. DNS permite usar nombres en lugar de memorizar números». Presenta el servidor y la red.
2. **Direccionamiento.** Muestra la tabla: explica que el servidor usa una IP fija, que .100–.200 son préstamos y que .50 es la reserva.
3. **Configuración DHCP.** Señala `subnet`, `range`, `option routers`, `option domain-name-servers` y los tiempos. Explica que una concesión es un préstamo temporal. Muestra que `hardware ethernet` identifica el cliente y `fixed-address` define la dirección reservada.
4. **Prueba dinámica.** Renueva la conexión del cliente y enseña la IP, el DNS y la puerta de enlace recibidos. Repite con el cliente de la MAC reservada y muestra su .50.
5. **Configuración DNS.** En `named.conf`, muestra las zonas y los reenviadores. En la zona directa explica A, CNAME y MX; en la inversa explica PTR. Señala que el punto final completa el nombre DNS.
6. **Pruebas DNS.** Ejecuta las consultas `dig`; explica cada pregunta y señala cada respuesta, incluidas la directa y la inversa.
7. **Cierre.** Resume qué se verificó. Mantén la cámara web en la esquina inferior derecha durante el video.

## Evidencias para el PDF y Teams

Incluye diagrama de red, tabla de direcciones, fragmentos comentados de los cuatro archivos y capturas reales del estado de servicios, renovación dinámica, MAC/reserva y consultas directa e inversa. Exporta el documento terminado a PDF. Publica esta carpeta en `Unidad_4/Tarea_4.1/` de un repositorio público y comparte el enlace del video público. No publiques contraseñas, claves ni capturas con datos privados.
