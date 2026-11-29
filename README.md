# Unidad 4: Servidores DNS, Web, FTP, DHCP, Correos

**Competencia específica:** Instala, configura y administra los diferentes servicios proporcionados bajo el esquema cliente/servidor para distintos sistemas operativos por medio de interfaz gráfica y línea de comandos.

---

## Arquitectura General de la Red y Servicios

Para el despliegue de las prácticas de la Unidad 4, se establece una red corporativa en un segmento privado aislado:

| Servicio / Rol | Nombre de Host / FQDN | Dirección IP | Protocolos / Puertos | Actividad |
| :--- | :--- | :--- | :--- | :--- |
| **Puerta de Enlace (Opcional)** | `gw.empresa.test` | `192.168.10.1` | - | Infraestructura |
| **Servidor DNS / DHCP** | `dns.empresa.test` / `dhcp.empresa.test` | `192.168.10.10` | DHCP (UDP 67/68), DNS (UDP/TCP 53) | Tarea 4.1 |
| **Servidor Web y Base de Datos** | `web.empresa.test` (`www.empresa.test`) | `192.168.10.20` | HTTP (80), HTTPS (443), MariaDB (3306) | Tarea 4.2 |
| **Servidor FTP / SFTP** | `ftp.empresa.test` / `sftp.empresa.test` | `192.168.10.20` | FTP (21, pasivo), SFTP/SSH (22) | Tarea 4.2 |
| **Servidor de Correo (MTA/MDA)** | `mail.empresa.test` | `192.168.10.30` | SMTP (25), Submission (587), IMAPS (993) | Tarea 4.3 |
| **Reserva Estática (Cliente)** | `estacion-fija.empresa.test` | `192.168.10.50` | DHCP Client (MAC fija) | Tarea 4.1 |
| **Pool Dinámico Clientes** | Rango DHCP automático | `192.168.10.100` – `192.168.10.200` | DHCP Dinámico | Tarea 4.1 |

---

## Estructura del Repositorio (Organizada para Demostración y Evaluación)

Cada actividad cuenta con sus **archivos de configuración declarativos** (exigidos por la rúbrica), su **script interactivo de aprovisionamiento automatizado** (para despliegue/simulación en un solo paso) y su documentación técnica resguardada en `docs/`:

```text
Unidad_4/
├── README.md                           # Índice general, topología corporativa y mapa de entrega
├── Tarea_4.1/                          # Servicios de infraestructura base: DHCP y DNS
│   ├── desplegar_dhcp_dns.sh           # [Automatización] Script interactivo de despliegue y simulación
│   ├── dhcpd.conf                      # [Esencial Rúbrica] Configuración de subred, rangos y reserva MAC
│   ├── named.conf                      # [Esencial Rúbrica] Servidor BIND9, reenviadores y zonas
│   ├── db.dominio.local                # [Esencial Rúbrica] Zona directa BIND9 (A, CNAME, MX, SPF)
│   ├── db.rev                          # [Esencial Rúbrica] Zona inversa BIND9 (PTR)
│   └── docs/                           # Documentación técnica y apoyo
│       ├── reporte_tecnico_4_1.md      # Memoria técnica exhaustiva línea por línea
│       ├── guion-video.md              # Guion narrativo para grabación
│       └── README.md                   # Guía de laboratorio de la actividad
├── Tarea_4.2/                          # Stack Web HTTPS, PHP, MySQL y Transferencia FTP/SFTP
│   ├── desplegar_web_sftp.sh           # [Automatización] Script interactivo de despliegue y simulación
│   ├── empresa.conf                    # [Esencial Rúbrica] Virtual Hosts Apache (80 redirect y 443 TLS)
│   ├── schema.sql                      # [Esencial Rúbrica] Esquema de BD relacional de prueba
│   ├── sshd_config.fragment            # [Esencial Rúbrica] Subsistema SFTP con chroot jail
│   ├── vsftpd.conf                     # [Esencial Rúbrica] Servidor FTP con chroot local
│   ├── public/                         # [Esencial Rúbrica] Raíz de documentos web
│   │   └── index.php                   # Aplicación PHP dinámica con PDO y sanitización XSS
│   └── docs/                           # Documentación técnica y apoyo
│       ├── reporte_tecnico_4_2.md      # Reporte técnico detallado con análisis criptográfico
│       ├── guion-video.md              # Guion narrativo para grabación
│       └── README.md                   # Guía de despliegue de la actividad
└── Tarea_4.3/                          # Servidor de Correo Electrónico (MTA/MDA)
    ├── desplegar_correo.sh             # [Automatización] Script interactivo de despliegue y prueba
    ├── main.cf                         # [Esencial Rúbrica] Parámetros de Postfix (MTA), TLS y Maildir
    ├── master.cf                       # [Esencial Rúbrica] Servicios Postfix y submission (587 TLS)
    ├── dovecot.conf                    # [Esencial Rúbrica] Configuración Dovecot (MDA), IMAPS y SASL
    ├── crear-buzon.sh                  # [Esencial Rúbrica] Script de aprovisionamiento Maildir (umask 077)
    └── docs/                           # Documentación técnica y apoyo
        ├── reporte_tecnico_4_3.md      # Documento técnico detallado con flujo SMTP/IMAP
        ├── guion-video.md              # Guion narrativo para grabación
        ├── README.md                   # Guía de verificación de la actividad
        └── logs/                       # Registros de transporte
            └── mail.log                # Trazabilidad completa de envío, recepción e IMAP
```

---

## Modo de Uso de los Scripts de Automatización

Cada script puede ejecutarse en dos modalidades:
1. **Modo Simulación (Seguro):** Presionar `[Enter]` en la confirmación. El script solicita los datos, genera los archivos en la carpeta de la tarea y valida la lógica sin requerir `sudo` ni alterar el sistema operativo.
2. **Modo Despliegue Real:** Escribir `APLICAR`. El script instala automáticamente los paquetes requeridos vía `apt-get`, compila certificados SSL/TLS con Subject Alternative Name (SAN), traslada los archivos a `/etc/`, valida la sintaxis (`named-checkconf`, `dhcpd -t`, `apachectl configtest`, `postfix check`) y arranca los servicios de red con `systemctl`.
