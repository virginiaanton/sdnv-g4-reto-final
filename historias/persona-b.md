# Historias: Persona B · P4, imágenes y automatización

[Volver al plan](../plan.md) · [Tareas](../tareas.md) · [Fases](../fases.md) · Otra persona: [Persona A](persona-a.md)

**Área:** repositorio, dudas abiertas, imágenes Docker de `access`, `cpe` y `wan`, programa P4, KNF `wan` con BMv2, controlador P4 y arranque y parada con un script.
**Carga:** 29 horas.
**Ficheros:** `img/vnf-access-of/`, `img/vnf-cpe-of/`, `img/vnf-wan-p4/`, `p4/`, `tf/vnf-wan.tf`, `tf/post-p4.tf`, `tf/dev2.tfvars`, `scripts/deploy-all.sh`, `scripts/destroy-all.sh`, `README.md`.

## Dependencias con la otra persona

| | Qué | Con quién |
| --- | --- | --- |
| Recibes | Configuración del ISP por gNMI en `main` (US-10) | A |
| Recibes | `dev2.tfvars` y el servicio de la P3.2 funcionando sobre el ISP nuevo (US-11) | A |
| Recibes | `qos/configurar-qos.sh` (US-21), para llamarlo desde `deploy-all.sh` | A |
| Entregas | Imágenes `vnf-access-of` y `vnf-cpe-of` en Docker Hub (US-14), antes de que A empiece US-20 | A |
| Entregas | Comandos para comprobar la política P4 (US-24), para `verify.sh` | A |

## Orden de trabajo

| Fase | Historia | Horas | Marcas | Estado |
| --- | --- | --- | --- | --- |
| 0 | [US-00 · Repositorio y convenciones](#us-00) | 1 | bloqueante | Pendiente |
| 0 | [US-01 · Escenario de partida y datos del escenario](persona-a.md#us-01) | 2 | bloqueante | Pendiente |
| 0 | [US-02 · Cerrar las dudas pendientes](#us-02) | 1 | | Pendiente |
| 1 | [US-14 · Imágenes de access y cpe con Ryu](#us-14) | 3 | entrega | Pendiente |
| 1 | [US-15 · Programa P4 de la KNF wan](#us-15) | 6 | bloqueante | Pendiente |
| 1 | [US-16 · Imagen Docker de wan con BMv2](#us-16) | 3 | | Pendiente |
| 2 | [US-23 · KNF wan con BMv2 desplegada con Terraform](#us-23) | 4 | integración | Pendiente |
| 2 | [US-24 · Controlador P4 y política SD-WAN](#us-24) | 5 | entrega | Pendiente |
| 3 | [US-30 · Arranque y parada con un solo script](#us-30) | 4 | bloqueante | Pendiente |

US-01 la hacéis las dos, cada una en su VM; su detalle está en el fichero de A.

---

## Fase 0: Preparación

<a id="us-00"></a>
### US-00 · Repositorio y convenciones

**Estado:** Pendiente · **Horas:** 1 · **Depende de:** — · **Bloquea a:** todas

Repositorio privado en GitHub (`virginiaanton/sdnv-g4-reto-final`), con la compañera como colaboradora. Contiene el código de la asignatura **sin su historial** (un solo commit inicial nuestro) y la planificación. El `README.md` es todavía el de la asignatura; el del grupo se escribe en US-30.

Para clonarlo (A):

```shell
mkdir -p ~/shared/sdnv-final && cd ~/shared/sdnv-final
git clone https://github.com/virginiaanton/sdnv-g4-reto-final.git sdnv-g4-reto
git config --global --add safe.directory /home/upm/shared/sdnv-final/sdnv-g4-reto
```

Los cambios de la guía (`doc/rdsv-final.md`) se leen en el repositorio de la asignatura en GitHub; si cambian ficheros de código que nos afecten, se copian a mano.

**Pruebas:** las dos podéis hacer `git pull` y `git push`; en GitHub se ven `CLAUDE.md`, `plan.md`, `tareas.md`, `fases.md`, `historias/` y `decisions.md`.

<a id="us-02"></a>
### US-02 · Cerrar las dudas pendientes

**Estado:** Pendiente · **Horas:** 1 · **Depende de:** —

Preguntar en el foro de Moodle las dudas 2 y 4 de la [sección 2 del plan](../plan.md#2-dudas-estado) (KNF `ctrl` y protocolo de las pruebas de QoS). A menudo, mirar en GitHub la fecha de "Última actualización" de `doc/rdsv-final.md` en `educaredes/terraform-sdwan` y, si ha cambiado, leer qué hay nuevo. Cada respuesta se apunta en `decisions.md` y en la tabla de dudas.

**Pruebas:** preguntas publicadas en el foro; tabla de dudas del plan al día.

---

## Fase 1: Componentes en paralelo

<a id="us-14"></a>
### US-14 · Imágenes de access y cpe con Ryu

**Estado:** Pendiente · **Horas:** 3 · **Depende de:** US-01 · **Bloquea a:** US-20

Imágenes de `access` y `cpe` con OVS, Ryu y la aplicación de QoS de la P1.2, para que A pueda controlar `brint` por OpenFlow desde dentro de cada KNF (D-001, D-002).

- `img/vnf-access-of/Dockerfile`: `FROM educaredes/vnf-wan` (ya trae OVS, Ryu y `curl`). Copiar `qos_simple_switch_13.py` de la P1.2 a la carpeta `ryu/app` de la imagen (la ruta se ve con `python -c "import ryu, os; print(os.path.dirname(ryu.__file__))"`) y un `README.txt` con vuestros nombres (sección 2.2 de la guía).
- `img/vnf-cpe-of/Dockerfile`: `FROM <cuenta>/vnf-access-of`, con `iptables`, `iperf3` y `vnx_config_nat` (de `img/vnf-cpe/`).
- `docker build` y `docker push` de las dos.
- Si la imagen base da problemas, la alternativa está en D-002.

**Pruebas:**
- Las dos imágenes están en Docker Hub.
- `docker run --rm -it --privileged <cuenta>/vnf-access-of bash`: se arranca OVS con `/usr/share/openvswitch/scripts/ovs-ctl start`, después `ryu-manager ryu.app.rest_qos ryu.app.qos_simple_switch_13 ryu.app.rest_conf_switch` sin errores, y `curl localhost:8080/qos/rules/all` responde.
- En la de `cpe`, `iperf3 --version` y `iptables --version` funcionan.
- `cat /README.txt` muestra vuestros nombres.

**Capturas:** `docs/capturas/us-14-ryu-arranca.txt`.

<a id="us-15"></a>
### US-15 · Programa P4 de la KNF wan

**Estado:** Pendiente · **Horas:** 6 · **Depende de:** US-01 · **Bloquea a:** US-16, US-23, US-24

Un programa P4 (arquitectura v1model) cuyas tablas permitan las mismas decisiones que las reglas OpenFlow de la `wan` en la P3.2. Puertos de BMv2 con los mismos números que en la P3.2 (D-005): 1 = `axswan` (access), 2 = `net1` (MPLS), 3 = `cpewan` (cpe).

| Regla P3.2 | Prioridad | Coincidencia | Acción en P4 |
| --- | --- | --- | --- |
| `sdedgeN/to-voip` | 45002 | puerto 1 e IPv4 destino 10.20.(otra sede).192/26 | `forward(2)` |
| `to-voip-gw` | 45001 | puerto 1 y MAC destino 00:00:00:00:00:20 | `forward(2)` |
| `from-mpls` | 45001 | puerto 2 | `forward(1)` |
| `broadcast-from-axs` | 45000 | puerto 1 y MAC destino ff:ff:ff:ff:ff:ff | `broadcast(1)`: grupo 1 = puertos 2 y 3 |
| `to-cpe` | 40000 | puerto 1 | `forward(3)` |
| `from-cpe` | 40000 | puerto 3 | `forward(1)` |

- Parser Ethernet → IPv4. Tabla `sdwan_fwd` con claves ternarias `standard_metadata.ingress_port`, `hdr.ethernet.dstAddr` y `hdr.ipv4.dstAddr`; acciones `forward`, `broadcast` y `drop`; acción por defecto `drop`.
- En *egress*, descartar las copias de *broadcast* que salen por el puerto de entrada.
- Un contador directo en la tabla, para enseñar cuántos paquetes usa cada entrada (como `n_packets` en la P3.2).
- Compilar:
  ```shell
  docker run --rm -v $PWD/p4:/p4 p4lang/p4c \
    p4c --target bmv2 --arch v1model -o /p4/build /p4/sdedge.p4
  ```
- **Atención:** antes de escribir las reglas, comprobar en qué sentido ordena `simple_switch_CLI` las prioridades de las entradas ternarias, con dos entradas que se solapen (D-006).

**Pruebas:**
- Compila sin errores y genera `p4/build/sdedge.json`.
- Las reglas de la sede 1 se cargan con `simple_switch_CLI` sin errores y `table_dump sdwan_fwd` las muestra.

**Capturas:** `docs/capturas/us-15-compilacion.txt`, `us-15-table-dump.txt`.

<a id="us-16"></a>
### US-16 · Imagen Docker de wan con BMv2

**Estado:** Pendiente · **Horas:** 3 · **Depende de:** US-15 · **Bloquea a:** US-23

`img/vnf-wan-p4/Dockerfile` a partir de `p4lang/behavioral-model` (o de `p4lang/p4c`, que trae también BMv2), con `iproute2`, `iputils-ping`, `tcpdump`, `ethtool` y `net-tools`, el JSON compilado en `/p4/sdedge.json` y el `README.txt`. Se publica en vuestra cuenta de Docker Hub (lo piden las diapositivas).

**Pruebas:** `<cuenta>/vnf-wan-p4` está en Docker Hub; dentro funcionan `simple_switch --help`, `simple_switch_CLI --help` y `getent hosts localhost`; `/p4/sdedge.json` existe.

**Capturas:** `docs/capturas/us-16-docker-push.txt`.

---

## Fase 2: Integración en el servicio sdedge

<a id="us-23"></a>
### US-23 · KNF wan con BMv2 desplegada con Terraform

**Estado:** Pendiente · **Horas:** 4 · **Depende de:** US-11, US-16 · **Bloquea a:** US-24

Partir del `vnf-wan.tf` de la P3.2 (`vnf-wan.tf.openflow_sw`) y quitar OVS, `brwan` y Ryu.
- Imagen `<cuenta>/vnf-wan-p4`.
- Crear `axswan` (VNI 3) y `cpewan` (VNI 5) como en la P3.2 y mantener la ruta `/32` hacia `access` por `169.254.1.1`.
- Esperar a que existan `axswan`, `net1` y `cpewan`, levantarlas, desactivar *offload* (`ethtool -K <if> tx off`) y arrancar:
  ```shell
  simple_switch -i 1@axswan -i 2@net1 -i 3@cpewan --thrift-port 9090 \
    --log-file /tmp/bmv2 /p4/sdedge.json &
  ```
- Quitar el NodePort de Ryu de la `wan` (31880 y 31881) y la llamada a `ryu-flows.sh`.

**Pruebas:**
- El pod está en *Running* y `simple_switch_CLI` dentro del pod muestra los tres puertos (`show_ports`).
- Con la tabla vacía, h1 → h2 no funciona (señal de que el tráfico pasa por BMv2) y h1 → 8.8.8.8 sigue funcionando.

**Capturas:** `docs/capturas/us-23-show-ports.txt`, `us-23-ping-sin-reglas.txt`.

<a id="us-24"></a>
### US-24 · Controlador P4 y política SD-WAN

**Estado:** Pendiente · **Horas:** 5 · **Depende de:** US-23 · **Bloquea a:** US-30, US-31

Como operadora del servicio, quiero un controlador que rellene las tablas P4 de la `wan` de cada sede para que los PCs vayan por el túnel VXLAN de Internet y los teléfonos y voip-gw por MPLS (D-006).

- `p4/controller/p4-controller.sh <sede>`: genera las reglas de la tabla de US-15 para esa sede (el prefijo de teléfonos es el de la otra sede) y el grupo de *broadcast* (`mc_mgrp_create 1`, `mc_node_create 0 2 3`, `mc_node_associate 1 <handle>`), y las carga con `kubectl exec -i -n rdsv vnf-wan-siteN -- simple_switch_CLI < reglas`.
- `tf/post-p4.tf` lo lanza cuando las dos `wan` están listas.
- Pasar a A los comandos de comprobación para `verify.sh` (`table_dump`, `counter_read`).
- Solo si sobra tiempo: controlador con P4Runtime (`simple_switch_grpc` y `p4runtime-shell`).

**Pruebas:**
- h1 → h2 funciona y la captura en isp1 `e1-2` muestra VXLAN con VNI 12 (camino por Internet).
- t1 → t2 funciona y `tcpdump -i net1` en la `wan` de la sede 1 muestra el ICMP sin encapsular (camino por MPLS).
- t1 → voip-gw (10.20.0.254) funciona por MPLS.
- Los contadores de cada entrada suben con cada prueba.
- `traceroute` de h1 a h2 y de t1 a t2 da los mismos saltos que en la P3.2.

**Capturas:** `docs/capturas/us-24-table-dump.txt`, `us-24-captura-vxlan.png`, `us-24-tcpdump-net1.txt`, `us-24-contadores.txt`, `us-24-traceroute.txt`.

---

## Fase 3: Automatización y verificación

<a id="us-30"></a>
### US-30 · Arranque y parada con un solo script

**Estado:** Pendiente · **Horas:** 4 · **Depende de:** US-13, US-21, US-24 · **Bloquea a:** US-33

En el oral se pide arrancar el escenario desde cero (sección 6.5 de la guía).

`scripts/deploy-all.sh`, en este orden:
1. Comprobaciones previas: `$SDWNS`, switches OVS y NAD de Multus.
2. `sudo vnx -f vnx/sdedge_nfv_sedes.xml -t`.
3. `clab/sdw-clab-deploy.sh` (con la configuración gNMI de US-10).
4. Copia de `docker/` a `/home/upm/telemetria` y `docker compose up -d` (después de Containerlab, porque usa su red Docker `clab`).
5. `terraform init` y `terraform apply -auto-approve --var-file=dev2.tfvars`, que lanza `post-qos.tf` y `post-p4.tf`.
6. Resumen final con las URL: Prometheus (9090), Grafana (3000) y API de Ryu.

`scripts/destroy-all.sh`: lo mismo en orden inverso.

Con `set -e`, un mensaje por paso y esperas activas (no `sleep` fijos). Actualizar el `README.md` con el procedimiento.

**Pruebas:**
- En una VM recién arrancada, `deploy-all.sh` lo deja todo funcionando en menos de 15 minutos.
- `destroy-all.sh` seguido de `deploy-all.sh` vuelve a funcionar.
- Si falla un paso, el script para y dice cuál.

**Capturas:** `docs/capturas/us-30-deploy-all.txt`, con la salida completa y el tiempo.
