# Reto final SDNV 2026-27 · Grupo G4

**SD-WAN sobre Kubernetes con gNMI, OpenFlow con QoS y P4**

Partimos del servicio SD-WAN *sdedge* de la práctica 3.2 (KNF `access`, `cpe` y `wan` en microk8s, desplegadas con Terraform) y lo hemos modificado para que:

1. **isp1 e isp2** (Nokia SR Linux en Containerlab) se configuren por **gNMI** y se monitoricen con **gNMIc, Prometheus y Kafka**, con un panel de **Grafana**.
2. Los switches `brint` de `access` y `cpe` sean **switches OpenFlow** controlados por un **Ryu** dentro de cada KNF, con la **QoS de G4** aplicada por la API REST de Ryu.
3. La KNF `wan` sea un switch **BMv2** con un **programa P4** propio, cuyas tablas rellena un controlador.
4. Todo arranque **desde cero con un solo script** y se compruebe con otro.

## Índice

- [Arquitectura](#arquitectura)
- [Estructura del repositorio](#estructura-del-repositorio)
- [Política SD-WAN](#política-sd-wan)
- [Decisiones de diseño](#decisiones-de-diseño)
- [Puesta en marcha](#puesta-en-marcha)
- [Resultados](#resultados)
- [Problemas resueltos](#problemas-resueltos)

## Arquitectura

### Por dónde va el tráfico

Detalle de la sede 1; la sede 2 es igual (con `10.20.2.0/24`, `10.100.2.1` e isp2).

```mermaid
flowchart TB
    subgraph S1["Sede 1 · VNX"]
        direction LR
        h1["h1 · PC<br/>10.20.1.2"] --- r1["r1"]
        t1["t1 · teléfono<br/>10.20.1.200"] --- r1
        r1 --- bcg1["bcg1"]
    end

    subgraph ACCESS["KNF access"]
        direction LR
        abrint["brint · OpenFlow<br/>colas de QoS en axscpe"]
        abrwan["brwan"]
    end

    subgraph CPE["KNF cpe"]
        direction LR
        cbrint["brint · OpenFlow<br/>192.168.255.254 · NAT"]
        cbrwan["brwan"]
    end

    subgraph WAN["KNF wan"]
        bmv2["BMv2 · sdedge.p4"]
    end

    subgraph NET["Internet · Containerlab"]
        direction LR
        isp1["isp1"] --- isp2["isp2"]
        isp1 --- s1["s1<br/>10.100.3.3"]
    end

    mpls["Red MPLS<br/>voip-gw 10.20.0.254"]
    s2["Sede 2<br/>(igual que la sede 1)"]

    bcg1 -- "vxlan2" --- abrint
    bcg1 -- "vxlan1" --- abrwan
    abrint -- "axscpe" --- cbrint
    abrwan -- "axswan · puerto 1" --- bmv2
    bmv2 -- "cpewan · puerto 3" --- cbrwan
    bmv2 -- "net1 · puerto 2" --- mpls
    cbrint -- "NAT · 10.100.1.1" --- isp1
    cbrwan -- "túnel sr1sr2" --- isp1
    isp2 --- s2
    mpls --- s2
```

Los PCs de una sede a la otra salen de la `wan` por `cpewan` y cruzan Internet en el túnel `sr1sr2`; los teléfonos y voip-gw salen por `net1` a la red MPLS; lo que va a Internet sale por el `brint` de la `cpe` con NAT. La QoS de G4 se aplica en `axscpe`, a la subida hacia 192.168.255.254.

### Quién configura y vigila cada parte

```mermaid
flowchart LR
    qos["qos/configurar-qos.sh"] -- "API REST" --> ryua["Ryu en access"]
    ryua -- "OpenFlow · OVSDB" --> brinta["brint de access"]
    ryuc["Ryu en cpe"] -- "OpenFlow" --> brintc["brint de cpe"]
    p4c["p4-controller.sh"] -- "simple_switch_CLI" --> bmv2["BMv2 de la wan"]
    clab["sdw-clab-deploy.sh"] -- "gnmic set" --> isps["isp1 e isp2"]
    isps -- "gNMI subscribe" --> gnmic["gNMIc"]
    gnmic --> prom["Prometheus"] --> graf["Grafana"]
    gnmic --> kafka["Kafka<br/>traffic-stats · interface-status"]
```

Figura original de la asignatura: [`doc/img/global-arch-tun-final.drawio.png`](doc/img/global-arch-tun-final.drawio.png).

## Estructura del repositorio

Marcado con ★ lo que es nuevo nuestro y con ✎ lo que hemos modificado. Lo demás viene del repositorio de la asignatura sin cambios.

```
.
├── bin/                            prepare-k8slab (prepara la VM) y sdw-knf-consoles
├── clab/                           Internet simulada con Containerlab (isp1, isp2, s1)
│   ├── sdw-clab-deploy.sh        ✎ usa la topología y los isp*.cfg locales y configura isp1 e isp2 por gNMI
│   ├── gnmi/                     ★ variables de las plantillas gNMI: una por interfaz y por ruta
│   └── configure_ip_*.yaml         plantillas de gnmic set
├── docker/                         stack de telemetría
│   ├── docker-compose.yaml       ✎ añade Grafana con volumen propio y límite de 1 CPU
│   ├── gnmic-subscription.yaml   ✎ un target por router; traffic-stats (cada 5 s) e interface-status (on-change)
│   ├── prometheus/prometheus.yaml
│   └── grafana/                  ★ fuente de datos y panel cargados por provisioning
├── img/
│   ├── vnf-access-of/            ★ OVS + Ryu + qos_simple_switch_13 (virginiaanton/vnf-access-of)
│   ├── vnf-cpe-of/               ★ lo anterior + NAT + iperf3 (virginiaanton/vnf-cpe-of)
│   ├── vnf-wan-p4/               ★ BMv2 + programa P4 compilado (virginiaanton/vnf-wan-p4)
│   └── vnf-access, vnf-cpe, vnf-wan  imágenes de la P3.2
├── p4/                           ★
│   ├── sdedge.p4                   programa P4 de la wan (tabla ternaria sdwan_fwd con contador)
│   ├── controller/p4-controller.sh carga la política SD-WAN con simple_switch_CLI
│   └── test/                       prueba del programa en BMv2 sin Kubernetes y reglas de cada sede
├── qos/configurar-qos.sh         ★ QoS de G4 por la API REST de Ryu
├── tf/
│   ├── vnf-access.tf, vnf-cpe.tf ✎ nuevas imágenes, Ryu, brint en OpenFlow 1.3 y NodePort de su API
│   ├── vnf-wan.tf                ✎ BMv2 en lugar de OVS y Ryu
│   ├── post-qos.tf               ★ lanza qos/configurar-qos.sh
│   ├── post-p4.tf                ★ lanza el controlador P4 en las dos sedes
│   ├── dev2.tfvars               ★ las dos sedes
│   └── variables.tf, locals.tf, *.classic_sw, *.openflow_sw   Terraform de la P3.2
├── vnx/sdedge_nfv_sedes.xml      ✎ sedes y voip-gw; los hosts arrancan sin checksum offload
├── json/                           reglas OpenFlow de la wan de la P3.2 (referencia de las reglas P4)
├── scripts/                      ★
│   ├── deploy-all.sh               arranca todo desde cero
│   ├── destroy-all.sh              lo para todo en orden inverso
│   ├── verify.sh                   prueba automática: CORRECTO o FALLO por cada comprobación
│   └── us-done.py                  marca historias como hechas
├── docs/                         ★
│   ├── capturas/                   evidencias de cada prueba: us-<NN>-<qué>.txt / .png
│   ├── chuleta-telemetria.md       consultas de Prometheus y Kafka
│   ├── datos-escenario.md          direcciones, túneles VXLAN, puertos y credenciales
│   └── convenciones.md             ramas, commits y PR
├── doc/                            enunciados de la asignatura (rdsv-p32.md y la guía del reto, rdsv-final.md)
├── decisions.md                  ★ registro de decisiones
├── reto-final-26-27.md           ★ resumen del enunciado
└── plan.md, fases.md, tareas.md, historias/  ★ planificación del trabajo
```

## Política SD-WAN

| Tráfico | Camino |
| --- | --- |
| PC a PC entre sedes (h1 ↔ h2) | Túnel VXLAN `sr1sr2` (VNI 12) por Internet, a través de isp1 e isp2 |
| Teléfono a teléfono (t1 ↔ t2) y teléfonos a voip-gw (10.20.0.254) | Red MPLS (`net1`) |
| Hacia Internet (s1, 8.8.8.8) | `cpe` de la sede, con NAT |

La decide la KNF `wan` de cada sede, un BMv2 con tres puertos: 1 = `axswan` (hacia la sede), 2 = `net1` (MPLS) y 3 = `cpewan` (hacia la `cpe` e Internet). El controlador carga en la tabla `sdwan_fwd` estas seis reglas, traducción de las reglas OpenFlow de la P3.2. En `simple_switch_CLI` gana la entrada con el número de prioridad **más bajo** (D-006).

| Prioridad | Coincidencia | Acción | Equivale en la P3.2 a |
| --- | --- | --- | --- |
| 1 | Puerto 1 e IPv4 destino 10.20.(otra sede).192/26 | `forward(2)`: MPLS | `to-voip` |
| 2 | Puerto 1 y MAC destino 00:00:00:00:00:20 | `forward(2)`: MPLS | `to-voip-gw` |
| 2 | Puerto 2 | `forward(1)`: hacia la sede | `from-mpls` |
| 3 | Puerto 1 y MAC destino ff:ff:ff:ff:ff:ff | `broadcast(1)`: puertos 2 y 3 | `broadcast-from-axs` |
| 4 | Puerto 1 | `forward(3)`: hacia la `cpe` | `to-cpe` |
| 4 | Puerto 3 | `forward(1)`: hacia la sede | `from-cpe` |

Lo que no casa con ninguna entrada se descarta (acción por defecto `drop`). En *egress* se descartan las copias de *broadcast* que saldrían por el puerto de entrada, y cada entrada tiene un contador de paquetes y bytes, como `n_packets` en OpenFlow.

## Decisiones de diseño

Cada decisión, con las alternativas que valoramos y el porqué, está en [`decisions.md`](decisions.md).

| | Decisión |
| --- | --- |
| D-001 | Un Ryu dentro de `access` y otro dentro de `cpe`, no una KNF `ctrl` aparte: habla con su OVS por `127.0.0.1` y desde fuera solo se usa la API REST |
| D-002 | Las imágenes de `access` y `cpe` parten de `educaredes/vnf-wan`, que ya trae OVS y Ryu |
| D-003 | Las colas de QoS van en el puerto `axscpe` del `brint` de `access`, porque una cola solo controla lo que sale por un puerto |
| D-004 | Cola 0 con máximo de 6,5 Mbps, cola 1 con mínimo de 2,6 Mbps, y reglas UDP y TCP al puerto 5005, porque la tabla de requisitos no dice el protocolo |
| D-005 | Puertos de BMv2 con los mismos números que los puertos OpenFlow de la P3.2, para traducir las reglas una a una |
| D-006 | Controlador P4 con `simple_switch_CLI` (Thrift) en vez de P4Runtime: no hay que instalar nada en la VM ni abrir puertos |
| D-007 | API de Ryu por NodePort: 31890/31891 en `access` y 31892/31893 en `cpe` |
| D-008 | `datapath-id` de `brint`: `0x10` en `access` y `0x20` en `cpe`, iguales en las dos sedes |
| D-009 | La telemetría se despliega desde una copia en `/home/upm/telemetria`, porque Prometheus no arranca desde `~/shared` |
| D-010 | *Topics* de Kafka `traffic-stats` e `interface-status`, compartidos por los dos routers; el origen se ve en la etiqueta `source` |
| D-011 | De las partes opcionales, solo Grafana |
| D-012 | Pruebas de iperf3 con UDP y paquetes de 1200 bytes, para no fragmentar en los dos túneles VXLAN |

## Puesta en marcha

### Requisitos

- VM *VNXLAB2026-yang-v1* con 4 CPU y 8 GB de RAM como mínimo (mejor 10 o 12 GB). Repositorio en la carpeta compartida (`~/shared/...`).
- Una sola vez por VM, con todo parado:
  - `bin/prepare-k8slab` y `source ~/.bashrc` (instala microk8s y Terraform, crea el namespace `rdsv`, Multus y los switches OVS).
  - `sudo apt install -y jq` (lo usa el configurador de QoS).
  - `iperf3` en la imagen de VNX, con el escenario VNX parado:

    ```bash
    sudo vnx --modify-rootfs /usr/share/vnx/filesystems/vnx_rootfs_lxc_ubuntu64-24.04-v025-vnxlab/
    # dentro, como root/xxxx:
    apt-get update && apt-get install -y iperf3 && halt -p
    ```

### Arranque, comprobación y parada

Desde cualquier carpeta del repositorio:

```bash
scripts/deploy-all.sh    # arranca todo desde cero (unos 3 minutos)
scripts/verify.sh        # comprueba el escenario: tiene que terminar en "TODO CORRECTO"
scripts/destroy-all.sh   # lo para todo, en orden inverso
```

`deploy-all.sh` hace, en este orden:

0. Comprobaciones previas: microk8s, switches OVS, redes de Multus y `jq`. Si queda algo de un arranque anterior, se para y pide lanzar antes `destroy-all.sh`.
1. Sedes remotas y `voip-gw` con VNX (`vnx/sdedge_nfv_sedes.xml`).
2. Internet con Containerlab y configuración de isp1 e isp2 por gNMI (y comprueba que ha entrado).
3. Telemetría con Docker Compose (gNMIc, Kafka, Prometheus y Grafana), copiada a `/home/upm/telemetria`.
4. KNF `access`, `cpe` y `wan` con Terraform (`tf/dev2.tfvars`), que al final aplica la QoS de G4 y carga las tablas P4.
5. Resumen con los pods y las direcciones de los servicios.

Si un paso falla, el script se para con `ERROR:` y dice cuál.

`verify.sh` imprime CORRECTO o FALLO por cada prueba: pods, conectividad (ping y TCP entre sedes), isp1 e isp2 por gNMI, telemetría, OpenFlow, QoS (con una prueba de iperf3), tablas P4 y política SD-WAN. Con `--sin-iperf` se salta la prueba de iperf3. Si termina con un `AVISO` de que microk8s se ha reiniciado, los FALLO de las pruebas con `kubectl` pueden no ser reales: hay que repetir.

Los comandos para probar cada parte a mano, con lo que tienen que responder, están en [`docs/chuleta-oral.md`](docs/chuleta-oral.md).

> Antes de apagar la VM, `scripts/destroy-all.sh`. No se apaga con el escenario en marcha.

### Servicios

| Servicio | Dirección |
| --- | --- |
| Prometheus | http://localhost:9090 |
| Grafana | http://localhost:3000 (el panel se ve sin iniciar sesión; para editar, `admin` / `admin`) |
| API de Ryu en `access` | http://localhost:31890 (sede 1), http://localhost:31891 (sede 2) |
| API de Ryu en `cpe` | http://localhost:31892 (sede 1), http://localhost:31893 (sede 2) |
| gNMI de isp1 e isp2 | `clab-sdedge-nfv-internet-isp1:57400` y `...-isp2:57400` (`admin` / `NokiaSrl1!`) |
| Kafka | contenedor `kafka`, puerto 9092 |

Para ver tráfico en Grafana, por ejemplo de h1 a h2 (pasa por `isp1` e `isp2`; todos los hosts tienen un servidor iperf3 en el puerto 5201):

```bash
sudo lxc-attach -n h1 -- iperf3 -c 10.20.2.2 -u -b 5M -l 1200 -t 60
```

## Resultados

- **Despliegue desde cero:** `deploy-all.sh` deja el escenario listo en unos 3 minutos ([salida completa](docs/capturas/us-30-deploy-all.txt)).
- **Verificación:** `verify.sh` pasa todas las pruebas: pods, conectividad de las dos sedes, isp1 e isp2, telemetría, los cuatro `brint` conectados a Ryu, QoS de las dos sedes y tablas P4 ([salida](docs/capturas/us-31-verify.txt)).
- **QoS de G4** (h1 → `cpe` de la sede 1, UDP a 10 Mbps, `-l 1200`):

| Prueba | Recibido |
| --- | --- |
| Solo puerto 5006 (cola 0) | 7,20 Mbps |
| Solo puerto 5005 (cola 1) | 6,65 Mbps |
| Los dos a la vez: 5005 | 4,68 Mbps (mínimo garantizado: 2,6) |
| Los dos a la vez: 5006 | 1,06 Mbps |
| Los dos a la vez: total | 5,74 Mbps (máximo: 6,5) |

Sin QoS llegarían unos 10 Mbps. Con congestión, el puerto 5005 mantiene su mínimo y se lleva casi todo el sobrante por el reparto proporcional de HTB. Lo que pasa de 6,5 en las pruebas de un solo flujo es la cola, que sigue vaciándose después de que el emisor pare. Detalle en [`docs/capturas/us-22-resultados.md`](docs/capturas/us-22-resultados.md).

- **Grafana:**

<img alt="Panel de Grafana con el tráfico de isp1 e isp2" src="docs/capturas/us-32-grafana-buena.jpg" />

Todas las salidas de comandos y capturas que lo demuestran están en [`docs/capturas/`](docs/capturas/), con el formato `us-<NN>-<qué>`.

## Problemas resueltos

Problemas que aparecieron al juntarlo todo y la decisión que tomamos para cada uno.

| | Problema | Solución |
| --- | --- | --- |
| D-013 | Containerlab cambia las IPs de la VM en cada arranque; microk8s rehacía sus certificados, reiniciaba Kubernetes y mataba los pods. Con la VM saturada, además, perdía la elección de líder y se cerraba varios minutos. | `deploy-all.sh` crea `no-cert-reissue` y desactiva la elección de líder (con un solo nodo no aporta nada). Grafana guarda su base de datos en un volumen y está limitado a 1 CPU. |
| D-014 | La prueba de QoS de `verify.sh` daba entre 3,4 y 9,2 Mbps con la misma configuración, porque cada `kubectl exec` tardaba un tiempo distinto. | Las dos lecturas del contador y la espera se hacen dentro del pod, en un solo `kubectl exec`, para que el retraso de `kubectl` no cambie la duración de la ventana. |
| D-015 | El ping entre sedes funcionaba, pero TCP y UDP no: BMv2 reenvía los paquetes con el checksum a medio hacer por el *checksum offload* de los hosts. | `ethtool -K eth1 tx off` al arrancar h1, t1, h2, t2 y voip-gw, y pruebas TCP en `verify.sh`. |

---

Código de partida: repositorio de la asignatura, [`educaredes/terraform-sdwan`](https://github.com/educaredes/terraform-sdwan). Licencia en [`LICENSE`](LICENSE).