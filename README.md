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

## Estructura del Repositorio (Organizada para Pruebas, Demostración y Evaluación)

Cada actividad cuenta con sus **archivos de configuración declarativos** (exigidos por la rúbrica), su **script de despliegue interactivo** (para montar la infraestructura en un comando), su **script de reversión/rollback** (para limpiar todo y repetir pruebas desde cero) y su documentación técnica resguardada en `docs/`:

```text
Unidad_4/
├── README.md                           # Índice general, topología corporativa y mapa de entrega
├── Tarea_4.1/                          # Servicios de infraestructura base: DHCP y DNS
│   ├── desplegar_dhcp_dns.sh           # [Despliegue] Script interactivo de aprovisionamiento
│   ├── deshacer_dhcp_dns.sh            # [Rollback] Script de limpieza y reversión a estado inicial
│   ├── dhcpd.conf                      # [Rúbrica] Configuración de subred, rangos y reserva MAC
│   ├── named.conf                      # [Rúbrica] Servidor BIND9, reenviadores y zonas
│   ├── db.dominio.local                # [Rúbrica] Zona directa BIND9 (A, CNAME, MX, SPF)
│   ├── db.rev                          # [Rúbrica] Zona inversa BIND9 (PTR)
│   └── docs/                           # Documentación técnica y apoyo
│       ├── reporte_tecnico_4_1.md      # Memoria técnica exhaustiva línea por línea
│       ├── guion-video.md              # Guion narrativo para grabación
│       └── README.md                   # Guía de laboratorio de la actividad
├── Tarea_4.2/                          # Stack Web HTTPS, PHP, MySQL y Transferencia FTP/SFTP
│   ├── desplegar_web_sftp.sh           # [Despliegue] Script interactivo de aprovisionamiento
│   ├── deshacer_web_sftp.sh            # [Rollback] Script de limpieza y reversión a estado inicial
│   ├── empresa.conf                    # [Rúbrica] Virtual Hosts Apache (80 redirect y 443 TLS)
│   ├── schema.sql                      # [Rúbrica] Esquema de BD relacional de prueba
│   ├── sshd_config.fragment            # [Rúbrica] Subsistema SFTP con chroot jail
│   ├── vsftpd.conf                     # [Rúbrica] Servidor FTP con chroot local
│   ├── public/                         # [Rúbrica] Raíz de documentos web
│   │   └── index.php                   # Aplicación PHP dinámica con PDO y sanitización XSS
│   └── docs/                           # Documentación técnica y apoyo
│       ├── reporte_tecnico_4_2.md      # Reporte técnico detallado con análisis criptográfico
│       ├── guion-video.md              # Guion narrativo para grabación
│       └── README.md                   # Guía de despliegue de la actividad
└── Tarea_4.3/                          # Servidor de Correo Electrónico (MTA/MDA)
    ├── desplegar_correo.sh             # [Despliegue] Script interactivo de aprovisionamiento
    ├── deshacer_correo.sh              # [Rollback] Script de limpieza y reversión a estado inicial
    ├── main.cf                         # [Rúbrica] Parámetros de Postfix (MTA), TLS y Maildir
    ├── master.cf                       # [Rúbrica] Servicios Postfix y submission (587 TLS)
    ├── dovecot.conf                    # [Rúbrica] Configuración Dovecot (MDA), IMAPS y SASL
    ├── crear-buzon.sh                  # [Rúbrica] Script de aprovisionamiento Maildir (umask 077)
    └── docs/                           # Documentación técnica y apoyo
        ├── reporte_tecnico_4_3.md      # Documento técnico detallado con flujo SMTP/IMAP
        ├── guion-video.md              # Guion narrativo para grabación
        ├── README.md                   # Guía de verificación de la actividad
        └── logs/                       # Registros de transporte
            └── mail.log                # Trazabilidad completa de envío, recepción e IMAP
```

---

## Flujo de Trabajo para Laboratorio y Pruebas

Para practicar o grabar la demostración tantas veces como sea necesario:
1. **Desplegar:** Ejecutar `./desplegar_*.sh`, verificar el plan y confirmar con `APLICAR`.
2. **Probar:** Realizar las consultas `dig`, acceder al sitio web `https://www.empresa.test`, conectarse por SFTP o enviar correos de prueba.
3. **Limpiar / Revertir:** Ejecutar `./deshacer_*.sh` y confirmar con `DESHACER`. El script detendrá los servicios, purgará las colas, eliminará certificados y bases de datos temporales, devolviendo el sistema al estado limpio inicial listo para otra ejecución desde cero.
