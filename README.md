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

Las carpetas raíz de cada actividad contienen **exclusivamente los archivos esenciales que se muestran y explican en video**. Toda la documentación técnica, guiones de apoyo, logs y memorias se encuentran resguardados en las respectivas carpetas `docs/`:

```text
Unidad_4/
├── README.md                           # Índice general, topología corporativa y mapa de entrega
├── Tarea_4.1/                          # Servicios de infraestructura base: DHCP y DNS
│   ├── dhcpd.conf                      # [Esencial Video] Configuración de subred, rangos y reserva MAC
│   ├── named.conf                      # [Esencial Video] Servidor BIND9, reenviadores y zonas
│   ├── db.dominio.local                # [Esencial Video] Zona directa BIND9 (A, CNAME, MX, SPF)
│   ├── db.rev                          # [Esencial Video] Zona inversa BIND9 (PTR)
│   └── docs/                           # Documentación técnica y apoyo
│       ├── reporte_tecnico_4_1.md      # Memoria técnica exhaustiva línea por línea
│       ├── guion-video.md              # Guion narrativo para grabación
│       └── README.md                   # Guía de laboratorio de la actividad
├── Tarea_4.2/                          # Stack Web HTTPS, PHP, MySQL y Transferencia FTP/SFTP
│   ├── empresa.conf                    # [Esencial Video] Virtual Hosts Apache (80 redirect y 443 TLS)
│   ├── schema.sql                      # [Esencial Video] Esquema de BD relacional de prueba
│   ├── sshd_config.fragment            # [Esencial Video] Subsistema SFTP con chroot jail
│   ├── vsftpd.conf                     # [Esencial Video] Servidor FTP con chroot local
│   ├── public/                         # [Esencial Video] Raíz de documentos web
│   │   └── index.php                   # Aplicación PHP dinámica con PDO y sanitización XSS
│   └── docs/                           # Documentación técnica y apoyo
│       ├── reporte_tecnico_4_2.md      # Reporte técnico detallado con análisis criptográfico
│       ├── guion-video.md              # Guion narrativo para grabación
│       └── README.md                   # Guía de despliegue de la actividad
└── Tarea_4.3/                          # Servidor de Correo Electrónico (MTA/MDA)
    ├── main.cf                         # [Esencial Video] Parámetros de Postfix (MTA), TLS y Maildir
    ├── master.cf                       # [Esencial Video] Servicios Postfix y submission (587 TLS)
    ├── dovecot.conf                    # [Esencial Video] Configuración Dovecot (MDA), IMAPS y SASL
    ├── crear-buzon.sh                  # [Esencial Requisito] Script de aprovisionamiento Maildir (umask 077)
    └── docs/                           # Documentación técnica y apoyo
        ├── reporte_tecnico_4_3.md      # Documento técnico detallado con flujo SMTP/IMAP
        ├── guion-video.md              # Guion narrativo para grabación
        ├── README.md                   # Guía de verificación de la actividad
        └── logs/                       # Registros de transporte
            └── mail.log                # Trazabilidad completa de envío, recepción e IMAP
```

---

## Enlaces a Entregables y Documentación

1. **Tarea 4.1: DHCP y DNS**
   * Archivos para video: [dhcpd.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/dhcpd.conf), [named.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/named.conf), [db.dominio.local](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/db.dominio.local), [db.rev](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/db.rev).
   * Memoria técnica: [reporte_tecnico_4_1.md](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/docs/reporte_tecnico_4_1.md).
   * Guion de apoyo: [guion-video.md](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.1/docs/guion-video.md).

2. **Tarea 4.2: Web HTTPS y FTP/SFTP**
   * Archivos para video: [empresa.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/empresa.conf), [public/index.php](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/public/index.php), [schema.sql](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/schema.sql), [vsftpd.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/vsftpd.conf), [sshd_config.fragment](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/sshd_config.fragment).
   * Reporte técnico: [reporte_tecnico_4_2.md](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/docs/reporte_tecnico_4_2.md).
   * Guion de apoyo: [guion-video.md](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.2/docs/guion-video.md).

3. **Tarea 4.3: Correo SMTP e IMAP**
   * Archivos para video: [main.cf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/main.cf), [master.cf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/master.cf), [dovecot.conf](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/dovecot.conf), [crear-buzon.sh](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/crear-buzon.sh).
   * Documento técnico: [reporte_tecnico_4_3.md](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/docs/reporte_tecnico_4_3.md).
   * Registro de evidencia: [mail.log](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/docs/logs/mail.log).
   * Guion de apoyo: [guion-video.md](file:///C:/Dev/Rriojas/Unidad_4/Tarea_4.3/docs/guion-video.md).
