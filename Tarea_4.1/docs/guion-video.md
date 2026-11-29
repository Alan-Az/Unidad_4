# Guion detallado: video 4.1

Usa los valores reales del laboratorio y sustituye cualquier resultado de ejemplo. Muestra la cámara en la esquina inferior derecha durante la grabación.

## 1. Introducción y diagrama

**Mostrar:** diagrama de red y tabla de direcciones.

**Decir:** «En esta actividad configuré dos servicios básicos. DHCP entrega automáticamente los datos de red a las computadoras. DNS traduce nombres, como web.empresa.test, a direcciones que las computadoras pueden utilizar. La red es 192.168.10.0/24 y el servidor está en 192.168.10.10».

## 2. Explicar DHCP

**Mostrar:** dhcpd.conf.

**Decir:** «La palabra subnet indica a qué red se aplican las reglas. Netmask determina el tamaño de esa red. Range define las direcciones que pueden prestarse: desde .100 hasta .200. Las direcciones de servidores y la reserva quedan fuera de ese intervalo. Option routers indica la puerta de enlace, si realmente existe; domain-name-servers indica el DNS que recibirá cada cliente. El lease es un préstamo temporal: default-lease-time da el tiempo habitual y max-lease-time el máximo, ambos en segundos».

«La sección host identifica un equipo. Hardware ethernet contiene su dirección MAC y fixed-address la dirección reservada. Esto permite que el equipo registrado reciba la dirección .50. La MAC de este archivo debe corresponder a la interfaz real del cliente».

## 3. Demostrar DHCP

**Mostrar:** interfaz cliente, datos recibidos y renovación; después la MAC del cliente reservado y su IP.

**Decir:** «Este cliente recibe una dirección dentro del rango dinámico. Al renovar, compruebo también el DNS y la puerta de enlace. Ahora muestro la MAC del segundo cliente, que coincide con la reserva. Después de renovar recibe .50. La prueba se realiza en una red aislada para no repartir direcciones a equipos ajenos».

## 4. Explicar DNS y probar

**Mostrar:** named.conf, db.dominio.local y db.rev.

**Decir:** «Named.conf declara dos zonas. La directa responde preguntas sobre nombres; la inversa responde preguntas sobre direcciones. Los reenviadores se consultan para nombres que el servidor no resuelve localmente. En la zona directa, A une un nombre con una dirección IPv4; CNAME crea un alias; MX señala el servidor que recibe correo. En la zona inversa, PTR permite obtener un nombre a partir de una IP. El número de serie se incrementa cuando modificamos la zona».

**Mostrar:** `dig @192.168.10.10 web.empresa.test A +short` y `dig @192.168.10.10 -x 192.168.10.20 +short`.

**Decir:** «En el primer comando pregunto al DNS cuál es la dirección de web. En el segundo pregunto el nombre asociado a la dirección .20. La respuesta en pantalla muestra el resultado real. Con esto termino la demostración de DHCP y DNS».
