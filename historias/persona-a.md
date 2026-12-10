# Historias: Persona A · Red del ISP, telemetría, OpenFlow y QoS

[Volver al plan](../plan.md) · [Tareas](../tareas.md) · [Fases](../fases.md) · Otra persona: [Persona B](persona-b.md)

**Área:** configuración de isp1 e isp2 por gNMI, stack de telemetría (gNMIc, Prometheus, Kafka), `brint` de `access` y `cpe` con OpenFlow, QoS de G4 y script de verificación.
**Carga:** 27 horas (29 con Grafana).
**Ficheros:** `clab/sdw-clab-deploy.sh`, `clab/gnmi/`, `docker/`, `tf/vnf-access.tf`, `tf/vnf-cpe.tf`, `tf/post-qos.tf`, `qos/configurar-qos.sh`, `scripts/verify.sh`.

## Dependencias con la otra persona

| | Qué | Con quién |
| --- | --- | --- |
| Recibes | Imágenes `vnf-access-of` y `vnf-cpe-of` en Docker Hub (US-14) | B |
| Recibes | Comandos para comprobar la política P4 (US-24), para `verify.sh` | B |
| Entregas | Configuración del ISP por gNMI en `main` (US-10) | B |
| Entregas | `dev2.tfvars` y el servicio de la P3.2 funcionando sobre el ISP nuevo (US-11) | B |
| Entregas | NodePorts y `datapath-id` de los `brint` (US-20) | B |
| Entregas | `qos/configurar-qos.sh` (US-21), que llama `deploy-all.sh` | B |

## Orden de trabajo

| Fase | Historia | Horas | Marcas | Estado |
| --- | --- | --- | --- | --- |
| 0 | [US-01 · Escenario de partida y datos del escenario](#us-01) | 2 | bloqueante | Pendiente |
| 1 | [US-10 · Configuración de isp1 e isp2 por gNMI](#us-10) | 4 | bloqueante, entrega | Pendiente |
| 1 | [US-11 · Comprobación del ISP con el servicio de la P3.2](#us-11) | 2 | entrega | Pendiente |
| 1 | [US-12 · Tráfico de isp1 e isp2 en Prometheus](#us-12) | 4 | | Pendiente |
| 1 | [US-13 · Notificaciones de telemetría en Kafka](#us-13) | 2 | | Pendiente |
| 2 | [US-20 · brint de access y cpe controlados por OpenFlow](#us-20) | 4 | integración, entrega | Pendiente |
| 2 | [US-21 · Configurador de QoS de G4](#us-21) | 3 | | Pendiente |
| 2 | [US-22 · Validación de la QoS con iperf3](#us-22) | 3 | | Pendiente |
| 3 | [US-31 · Script de verificación automática](#us-31) | 3 | | Pendiente |
| 3 | [US-32 · Panel de Grafana (opcional)](#us-32) | 2 | | Pendiente |

---

## Fase 0: Preparación

<a id="us-01"></a>
### US-01 · Escenario de partida y datos del escenario

**Estado:** Pendiente · **Horas:** 2 (cada una, en su VM) · **Depende de:** — · **Bloquea a:** todas

Cada una en su VM:
- OVA *VNXLAB2026-yang-v1* con 8 GB de RAM como mínimo (10 o 12 GB si el ordenador lo permite) y 4 CPU; carpeta compartida en `/home/upm/shared`.
- `bin/prepare-k8slab` y `source ~/.bashrc`.
- `sudo vnx -f vnx/sdedge_nfv_sedes.xml -t` y `clab/sdw-clab-deploy.sh`.
- Instalar `iperf3` en la imagen de VNX, con el escenario VNX parado (sección 5.2 de la guía); hace falta en US-22:
  ```shell
  sudo vnx --modify-rootfs /usr/share/vnx/filesystems/vnx_rootfs_lxc_ubuntu64-24.04-v025-vnxlab/
  # dentro, como root/xxxx:
  apt-get update && apt-get install -y iperf3 && halt -p
  ```
- Cuenta en Docker Hub y `docker login` en la VM.
- Leer los ficheros que se van a cambiar: `tf/*.tf`, `tf/ryu-flows.sh`, `json/`, `clab/*`, `docker/*`.
- Revisar [docs/datos-escenario.md](../docs/datos-escenario.md) y corregir lo que no coincida con lo que se ve.

**Pruebas:**
- `echo $SDWNS` muestra `rdsv`.
- `sudo ovs-vsctl show` muestra `AccessNet1`, `AccessNet2`, `ExtNet1`, `ExtNet2` y `MplsWan`.
- `kubectl get -n $SDWNS network-attachment-definitions` muestra las redes de Multus.
- h1, t1 y r1 se hacen ping en 10.20.1.0/24 (y lo mismo en la sede 2).
- Se abren las consolas de isp1, isp2 y s1, y `show interface` en isp1 muestra `ethernet-1/3` con 10.0.0.1/30.
- `iperf3 --version` funciona en h1.

---

## Fase 1: Componentes en paralelo

<a id="us-10"></a>
### US-10 · Configuración de isp1 e isp2 por gNMI

**Estado:** Pendiente · **Horas:** 4 · **Depende de:** US-01 · **Bloquea a:** US-11, US-12, US-23

Como operadora del ISP, quiero que las direcciones y rutas de isp1 e isp2 se configuren por gNMI al desplegar Containerlab, para no tocar la CLI de los routers a mano.

Datos (sacados de isp1 e isp2 en `vnx/sdedge_nfv.xml` de la P3.2). `ethernet-1/3` y la ruta por defecto hacia el NAT ya vienen en `clab/isp1.cfg` e `isp2.cfg`.

| Router | Interfaz | Dirección | Red | Ruta estática |
| --- | --- | --- | --- | --- |
| isp1 | ethernet-1/1 | 10.100.1.254/24 | ExtNet1 | 10.100.2.0/24 vía 10.100.3.2 |
| isp1 | ethernet-1/2 | 10.100.3.1/24 | Internet | |
| isp2 | ethernet-1/1 | 10.100.2.254/24 | ExtNet2 | 10.100.1.0/24 vía 10.100.3.1 |
| isp2 | ethernet-1/2 | 10.100.3.2/24 | Internet | |

Pasos:
- **Atención:** `sdw-clab-deploy.sh` descarga la topología y los `isp*.cfg` de `raw.githubusercontent.com`. Hay que cambiarlo para que use los ficheros locales de `clab/`, o el script ignorará nuestros cambios.
- Un fichero de variables por interfaz y por ruta en `clab/gnmi/`:
  ```yaml
  # clab/gnmi/isp1-e1-1.yaml
  IF_NAME: ethernet-1/1
  IF_IP_PREFIX: 10.100.1.254/24
  ```
  ```yaml
  # clab/gnmi/isp1-ruta.yaml
  Name_NextHop: hacia-isp2
  IP_NextHop: 10.100.3.2
  Target_IP_Prefix: 10.100.2.0/24
  ```
- En el script, tras `containerlab deploy`, esperar a que gNMI responda (`gnmic ... capabilities` en bucle) y lanzar un `set` por fichero:
  ```shell
  GNMIC="gnmic -u admin -p NokiaSrl1! --skip-verify"
  $GNMIC -a clab-sdedge-nfv-internet-isp1:57400 set \
    --request-file configure_ip_address.yaml --request-vars gnmi/isp1-e1-1.yaml
  ```

**Pruebas:**
- `show interface` en isp1 e isp2 muestra las interfaces de la tabla activas y con su dirección.
- `show network-instance default ipv4 route` muestra la ruta estática de cada router.
- Desde s1: ping a 10.100.3.1, 10.100.3.2 y 8.8.8.8. Desde isp1: `ping 10.100.2.254 network-instance default`.
- Tras `sdw-clab-destroy.sh` y `sdw-clab-deploy.sh` todo vuelve a quedar igual, sin pasos a mano.

**Capturas:** `docs/capturas/us-10-isp1-interfaces.txt`, `us-10-isp1-rutas.txt` (y lo mismo para isp2), `us-10-ping-s1.txt`.

<a id="us-11"></a>
### US-11 · Comprobación del ISP con el servicio de la P3.2

**Estado:** Pendiente · **Horas:** 2 · **Depende de:** US-10 · **Bloquea a:** US-20, US-23

Antes de cambiar nada en las KNF, se despliega el servicio de la P3.2 tal cual sobre el ISP nuevo. Así, si algo falla después, se sabe que no es el ISP.

- Copiar a `tf/` el `dev2.tfvars` de la P3.2.
- `cp vnf-wan.tf.openflow_sw vnf-wan.tf`, `cp post-deployment.tf.openflow_sw post-deployment.tf`, `terraform init`, `terraform apply --var-file=dev2.tfvars`.
- Guardar este estado en la rama `plan-b-wan-ovs`, por si la parte P4 falla.

**Pruebas:**
- h1 → s1 (10.100.3.3) y h1 → 8.8.8.8.
- h1 → h2, y una captura en isp1 `e1-2` (`clab/sdw-clab-capture-traffic.sh clab-sdedge-nfv-internet-isp1 e1-2`) muestra VXLAN 10.100.1.1 ↔ 10.100.2.1 con VNI 12.
- t1 → t2 y t1 → voip-gw (10.20.0.254).

**Capturas:** `docs/capturas/us-11-pings.txt`, `us-11-captura-vxlan.png`.

<a id="us-12"></a>
### US-12 · Tráfico de isp1 e isp2 en Prometheus

**Estado:** Pendiente · **Horas:** 4 · **Depende de:** US-10 · **Bloquea a:** US-13, US-32

Como operadora del ISP, quiero ver en Prometheus la tasa de bits o paquetes de entrada y salida de las interfaces de isp1 e isp2.

- `docker/gnmic-subscription.yaml` (como en la P1.4): un *target* por router (`clab-sdedge-nfv-internet-isp1:57400` y `...-isp2:57400`) y una suscripción `traffic-stats` a `/interface[name=*]/statistics`, en modo *sample* cada **5 s**, con salida a Prometheus.
- `docker/prometheus/prometheus.yaml`: recoger las métricas de gNMIc.
- Arrancar fuera de `~/shared` (Nota 8 de la guía, D-009):
  ```shell
  rm -rf /home/upm/telemetria && cp -r docker /home/upm/telemetria
  chmod +rx /home/upm/telemetria/prometheus /home/upm/telemetria/prometheus/prometheus.yaml
  cd /home/upm/telemetria && docker compose up -d
  ```
  Se edita siempre en el repositorio, nunca en la copia.
- Buscar en Prometheus el nombre exacto de la métrica (escribir `in_octets`) y preparar consultas como `rate(<métrica>{interface_name="ethernet-1/2"}[30s]) * 8`. Apuntarlas para la chuleta del oral.

**Pruebas:**
- *Status → Targets* muestra gNMIc como *UP*.
- Con iperf3 de h1 a s1, la gráfica con `rate()` de `ethernet-1/1` y `ethernet-1/2` de isp1 sube y baja, y se distingue el router por la etiqueta de origen.
- El aviso que da Prometheus con `rate()` se puede ignorar (Nota 9 de la guía).

**Capturas:** `docs/capturas/us-12-targets.png`, `us-12-rate-isp1.png`, `us-12-rate-isp2.png`.

<a id="us-13"></a>
### US-13 · Notificaciones de telemetría en Kafka

**Estado:** Pendiente · **Horas:** 2 · **Depende de:** US-12

Como operadora del ISP, quiero que las notificaciones periódicas y las de cambio de estado se publiquen en Kafka en *topics* distintos (D-010).

- Dos salidas `kafka` en `gnmic-subscription.yaml` (formato `event`): `traffic-stats` para las estadísticas periódicas e `interface-status` para la nueva suscripción *on-change* a `/interface[name=*]/oper-state` y `/interface[name=*]/admin-state`.
- Leer un *topic*:
  ```shell
  docker exec -it kafka kafka-console-consumer.sh --bootstrap-server kafka:9092 --topic interface-status
  ```

**Pruebas:**
- `traffic-stats` recibe mensajes de los dos routers cada 5 s.
- Al deshabilitar por gNMI `ethernet-1/2` de isp2 (`gnmic set --update-path /interface[name=ethernet-1/2]/admin-state --update-value disable`) aparece un mensaje en `interface-status` con isp2 como origen, y otro al volver a habilitarla.

**Capturas:** `docs/capturas/us-13-traffic-stats.txt`, `us-13-interface-status.txt`.

---

## Fase 2: Integración en el servicio sdedge

<a id="us-20"></a>
### US-20 · brint de access y cpe controlados por OpenFlow

**Estado:** Pendiente · **Horas:** 4 · **Depende de:** US-11, US-14 · **Bloquea a:** US-21

Como operadora del servicio, quiero que los `brint` de `access` y `cpe` sean switches OpenFlow 1.3 controlados por un Ryu local, para poder aplicarles QoS por la API REST (D-001).

En `tf/vnf-access.tf` y `tf/vnf-cpe.tf`:
- Imagen de US-14.
- Antes de conectar `brint`: lanzar en segundo plano `ryu-manager ryu.app.rest_qos ryu.app.qos_simple_switch_13 ryu.app.rest_conf_switch` y esperar a que conteste en el puerto 8080. Con el modo `secure`, si Ryu no está listo `brint` no reenvía nada.
- Configurar `brint`:
  ```shell
  ovs-vsctl set bridge brint protocols=OpenFlow13
  ovs-vsctl set bridge brint other-config:datapath-id=<D-008>
  ovs-vsctl set-fail-mode brint secure
  ovs-vsctl set-controller brint tcp:127.0.0.1:6633
  ovs-vsctl set-manager ptcp:6632          # para que Ryu cree las colas por OVSDB
  ```
- Un `kubernetes_service_v1` NodePort para la API de Ryu en cada KNF (D-007).
- `brwan` no cambia.

**Pruebas:**
- En las dos KNF, `ovs-vsctl show` muestra `brint` con `is_connected: true` y `fail_mode: secure`.
- `ovs-ofctl -O OpenFlow13 dump-flows brint` muestra las entradas de `qos_simple_switch_13` (tabla 0 que salta a la tabla 1).
- h1 → 8.8.8.8, h1 → s1 y h1 → h2 siguen funcionando.
- `curl http://localhost:31890/v1.0/conf/switches` desde la VM devuelve el `datapath-id` de `brint`.

**Capturas:** `docs/capturas/us-20-ovs-access.txt`, `us-20-flows-brint.txt`, `us-20-pings.txt`.

<a id="us-21"></a>
### US-21 · Configurador de QoS de G4

**Estado:** Pendiente · **Horas:** 3 · **Depende de:** US-20 · **Bloquea a:** US-22, US-30

Como operadora del servicio, quiero un script que aplique por la API REST de Ryu los requisitos de G4: la subida de cada sede hacia 192.168.255.254 no pasa de 6,5 Mbps y el tráfico al puerto 5005 tiene al menos 2.600 kbps. Diseño en D-003 y D-004.

`qos/configurar-qos.sh`, lanzado por `tf/post-qos.tf`. Por sede:

```shell
RYU=http://localhost:31890        # Ryu de access, sede 1 (sede 2: 31891)
DPID=0000000000000010             # brint de access (D-008)
curl -X PUT -d '"tcp:127.0.0.1:6632"' $RYU/v1.0/conf/switches/$DPID/ovsdb_addr
sleep 2
curl -X POST -d '{"port_name": "axscpe", "type": "linux-htb", "max_rate": "6500000",
     "queues": [{"max_rate": "6500000"}, {"min_rate": "2600000"}]}' $RYU/qos/queue/$DPID
curl -X POST -d '{"match": {"nw_dst": "192.168.255.254", "nw_proto": "UDP", "tp_dst": "5005"},
     "actions": {"queue": "1"}}' $RYU/qos/rules/$DPID
curl -X POST -d '{"match": {"nw_dst": "192.168.255.254", "nw_proto": "TCP", "tp_dst": "5005"},
     "actions": {"queue": "1"}}' $RYU/qos/rules/$DPID
```

Cada respuesta se comprueba con `jq` y el script sale con error si alguna no es `success`.

**Pruebas:**
- `GET /qos/queue/$DPID` muestra `max-rate` 6500000 y la cola 1 con `min-rate` 2600000.
- `GET /qos/rules/$DPID` muestra las dos reglas hacia la cola 1.
- En `access`, `ovs-vsctl list qos` y `tc class show dev axscpe` muestran las colas HTB.
- Lanzar el script dos veces no rompe nada.

**Capturas:** `docs/capturas/us-21-queues.json`, `us-21-rules.json`, `us-21-tc-axscpe.txt`.

<a id="us-22"></a>
### US-22 · Validación de la QoS con iperf3

**Estado:** Pendiente · **Horas:** 3 · **Depende de:** US-21

Como profesora en el examen, quiero ver con iperf3 que se cumplen los requisitos de G4.

- En la `cpe` de la sede: `iperf3 -s -p 5005 -D` e `iperf3 -s -p 5006 -D`.
- En h1 (dos terminales para la prueba 2). `-l 1200` evita la fragmentación en los túneles VXLAN (D-012). El dato que vale es la línea *receiver*.
  ```shell
  iperf3 -c 192.168.255.254 -p 5006 -u -b 10M -l 1200 -t 30
  iperf3 -c 192.168.255.254 -p 5005 -u -b 4M  -l 1200 -t 20
  ```
- Resultados en una tabla en `docs/capturas/us-22-resultados.md`.

**Pruebas:**
- Prueba 1, límite global: un flujo de 10 Mbps a 5006 se recibe a unos 6,5 Mbps como mucho.
- Prueba 2, mínimo garantizado: con los dos flujos a la vez, el de 5005 recibe al menos 2,6 Mbps y la suma no pasa de 6,5 Mbps.
- Prueba 3, comparación: sin QoS los resultados son otros.
- Durante la prueba 2 suben los contadores de la regla de la cola 1 (`dump-flows brint`) y de las clases HTB (`tc -s class show dev axscpe`).
- Lo mismo en la sede 2.

**Capturas:** `docs/capturas/us-22-*.txt` y la tabla de resultados.

---

## Fase 3: Automatización y verificación

<a id="us-31"></a>
### US-31 · Script de verificación automática

**Estado:** Pendiente · **Horas:** 3 · **Depende de:** US-22, US-24 · **Bloquea a:** US-33

`scripts/verify.sh`, que se lanza en la VM e imprime CORRECTO o FALLO por cada prueba:
- Pods `access`, `cpe` y `wan` de las dos sedes en *Running*.
- Conectividad: h1 → h2, t1 → t2, t1 → voip-gw, h1 → s1 y h1 → 8.8.8.8 (con `sudo lxc-attach -n h1 -- ping ...`), en las dos sedes.
- isp1 e isp2: direcciones y rutas leídas con `gnmic get`.
- Telemetría: gNMIc *UP* en la API de Prometheus (`/api/v1/targets`) y al menos un mensaje en cada *topic* de Kafka.
- OpenFlow: controlador conectado en los cuatro `brint`.
- QoS: las colas y reglas de US-21 en la API de Ryu, y una prueba corta de iperf3 (10 s) que compruebe el máximo global.
- P4: las entradas de la tabla en las dos `wan` (comandos de B, US-24).

**Pruebas:** tras un despliegue desde cero todo sale CORRECTO; si se para la `wan` de una sede, las pruebas que dependen de ella salen FALLO.

<a id="us-32"></a>
### US-32 · Panel de Grafana (opcional)

**Estado:** Pendiente · **Horas:** 2 · **Depende de:** US-12

Solo si al empezar la fase 3 todo lo mínimo funciona (D-011). Grafana como un servicio más de `docker-compose.yaml` (puerto 3000), con la fuente de datos Prometheus y el panel cargados con ficheros de *provisioning* en `docker/grafana/`, para que aparezcan sin configurar nada en la web. Panel con la tasa de entrada y salida por interfaz de cada router.

**Pruebas:** tras `docker compose up -d` el panel aparece con datos sin tocar la web.

**Capturas:** `docs/capturas/us-32-grafana.png`.
