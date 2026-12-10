# Resumen del enunciado del reto final (SDNV 2026-27)

[Volver al plan](plan.md)

Resumen de las diapositivas del reto, de la tabla de requisitos de QoS y de la guía viva `doc/rdsv-final.md` del repositorio `educaredes/terraform-sdwan` (última actualización vista: 30/11/2026). Si hay dudas, mandan los originales.

## Objetivo

Modificar el escenario SD-WAN de la P3.2 para:
- aplicar configuración y monitorización basadas en YANG;
- sustituir la KNF `wan` por una nueva basada en P4;
- añadir QoS implementada con SDN mediante Ryu.

La red de acceso a Internet (isp1, isp2 y s1) se despliega ahora con Containerlab; las sedes y voip-gw siguen en VNX (`vnx/sdedge_nfv_sedes.xml`).

## Requisitos mínimos

1. Configuración y monitorización por gNMI de isp1 e isp2: tráfico de sus interfaces representado en Prometheus, y notificaciones de telemetría periódicas y por cambios publicadas en Kafka.
2. Sustituir los switches `brint` de `access` y `cpe` por switches controlados por OpenFlow.
3. Gestión de la QoS mediante la API REST de Ryu, con los requisitos de cada grupo.
4. Programa P4 y nueva KNF `wan` con un switch BMv2. El programa debe permitir reglas de reenvío similares a las de la P3.2.
5. Arranque y configuración automáticos con Terraform y scripts.
6. Conectividad IPv4 en la red corporativa y hacia Internet.
7. Control del camino del tráfico entre sedes (MPLS o túnel VXLAN) y hacia voip-gw, usando un controlador para rellenar las tablas del programa P4.

## Requisitos opcionales (hasta 1 punto extra)

- Sustituir el switch de `brgX` de la sede por uno OpenFlow controlado por un Ryu en la central, con QoS para limitar la subida de la red residencial.
- Balanceo de carga con P4.
- Red de acceso IPv6.
- Datos de monitorización en Grafana.
- Otros, consultándolo con los profesores.

## Requisitos de QoS del grupo G4

Entre `access` y `cpe`:

| Sentido | Global | Puerto destino 5005 |
| --- | --- | --- |
| Subida: sede remota → 192.168.255.254 | 6,5 Mbps | 2.600 kbps como mínimo |

## Detalles de la guía que hay que cumplir

- isp1 e isp2 (Nokia SR Linux) llegan sin las direcciones hacia las centrales (ExtNet1 10.100.1.0/24, ExtNet2 10.100.2.0/24) ni hacia el segmento Internet (10.100.3.0/24), y sin las rutas entre sedes. Se configuran con `gnmic set` dentro de `clab/sdw-clab-deploy.sh`, con las plantillas `configure_ip_address.yaml` y `configure_ip_routing.yaml`.
- Telemetría: estado operativo y estadísticas de **todas** las interfaces de isp1 e isp2. Periódicas a Prometheus; periódicas y *on-change* (estado operativo y administrativo) a Kafka. Intervalo de 5 s. En `gnmic-subscription.yaml`, un *target* por router.
- En el oral se pedirá dibujar en Prometheus, con `rate()`, la tasa de paquetes o bytes por segundo de entrada o salida de las interfaces, y analizar los mensajes de Kafka de cada tipo de suscripción, en *topics* separados.
- Prometheus no se puede desplegar desde `~/shared` por permisos (Nota 8).
- Las imágenes nuevas se publican en un repositorio propio de Docker Hub. La sección 2.2 pide un `README.txt` con los nombres del grupo copiado en la imagen.
- `iperf3` no viene en la imagen de VNX: se instala con `vnx --modify-rootfs` (sección 5.2).
- En el oral se pedirá arrancar el escenario desde cero: hay que automatizar todos los pasos obligatorios y documentar para copiar y pegar lo que quede manual (sección 6.5).

## Entrega y evaluación

- Antes del examen oral: memoria de resultados de 4 a 10 páginas y código.
- Examen oral: jueves 17 de diciembre (primera convocatoria); 19 a 21 de enero (segunda).

## Material recomendado

- Prácticas P1.2 (QoS con Ryu), P1.3 y P1.4 (gNMI, telemetría).
- Tutorial de QoS de Ryu: https://osrg.github.io/ryu-book/en/html/rest_qos.html
- iperf3 para medir prestaciones; foro de Moodle; documento de recomendaciones vivas.
