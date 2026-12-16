# Chuleta de pruebas del reto (G4)

Todos los comandos para comprobar cada parte del repositorio, con lo que hay que tener hecho antes y lo que tienen que responder. Las respuestas están sacadas de nuestras ejecuciones (`docs/capturas/`): las direcciones fijas tienen que salir iguales; tiempos, contadores, IPs de los pods y *timestamps* cambian en cada despliegue.

[Volver al README](../README.md)

## Direcciones IP del escenario

| Equipo | Interfaz o papel | Sede 1 | Sede 2 |
| --- | --- | --- | --- |
| hX (PC) | LAN de la sede | 10.20.1.2 | 10.20.2.2 |
| tX (teléfono) | LAN de la sede | 10.20.1.200 | 10.20.2.200 |
| Teléfonos (prefijo) | lo que la `wan` manda por MPLS | 10.20.1.192/26 | 10.20.2.192/26 |
| rX | LAN de la sede | 10.20.1.1 | 10.20.2.1 |
| rX | red corporativa (MPLS) | 10.20.0.1 | 10.20.0.2 |
| rX | hacia la `cpe` (Internet) | 192.168.255.253 | 192.168.255.253 |
| bcgX | AccessNetX | 10.255.0.2 | 10.255.0.2 |
| `access` | `netX` (AccessNetX) | 10.255.0.1 | 10.255.0.1 |
| `cpe` | `brint` (destino de la QoS) | 192.168.255.254 | 192.168.255.254 |
| `cpe` | `netX`, pública (ExtNetX) | 10.100.1.1 | 10.100.2.1 |
| ispX | `ethernet-1/1` (ExtNetX) | 10.100.1.254/24 | 10.100.2.254/24 |
| ispX | `ethernet-1/2` (Internet) | 10.100.3.1/24 | 10.100.3.2/24 |
| ispX | `ethernet-1/3` (NAT de la VM) | 10.0.0.1/30 | 10.0.0.5/30 |
| VM | otro extremo de `ethernet-1/3` | 10.0.0.2 (`isp1_e1-1`) | 10.0.0.6 (`isp2_e1-1`) |

| Equipo | Dirección |
| --- | --- |
| voip-gw | 10.20.0.254, MAC 00:00:00:00:00:20 (MplsWan) |
| s1 | 10.100.3.3 (Internet) |
| Destino externo de prueba | 8.8.8.8 |
| Gestión de Containerlab | 172.20.20.0/24 (`mgmt0` de isp1, isp2 y s1) |
| `eth0` de los pods | cambia en cada despliegue (10.1.x.x, Calico): `kubectl get pods -n $SDWNS -o wide` |

## Puertos

| Qué | Dónde | Puerto |
| --- | --- | --- |
| gNMI de isp1 e isp2 | `clab-sdedge-nfv-internet-ispX` | 57400 |
| Prometheus | VM | 9090 |
| Grafana | VM | 3000 |
| Kafka | contenedor `kafka` | 9092 |
| Zookeeper | contenedor `zookeeper` | 2181 |
| Consul (registro de gNMIc para Prometheus) | VM | 8500 |
| Salida Prometheus de gNMIc | contenedor `gnmic` | 9804 |
| API REST de Ryu | dentro de `access` y `cpe` | 8080 |
| API REST de Ryu en `access` (NodePort) | VM | 31890 (sede 1), 31891 (sede 2) |
| API REST de Ryu en `cpe` (NodePort) | VM | 31892 (sede 1), 31893 (sede 2) |
| OpenFlow (Ryu ↔ `brint`) | dentro de `access` y `cpe`, `127.0.0.1` | 6633 |
| OVSDB (Ryu crea las colas) | dentro de `access` y `cpe` | 6632 |
| Thrift de BMv2 (`simple_switch_CLI`) | dentro de la `wan` | 9090 |
| Servidor iperf3 de los hosts | h1, h2, t1, t2, voip-gw | 5201 |
| Pruebas de QoS (iperf3 en la `cpe`) | 192.168.255.254 | 5005 (cola 1), 5006 (cola 0) |

| Túnel VXLAN | Extremos | VNI | Puerto UDP |
| --- | --- | --- | --- |
| `vxlan1` | bcg ↔ `access` (`brwan`) | 1 | 4789 |
| `vxlan2` | bcg ↔ `access` (`brint`) | 2 | 8742 |
| `axswan` | `access` ↔ `wan` | 3 | 4788 |
| `axscpe` | `access` ↔ `cpe` (aquí van las colas) | 4 | 8742 |
| `cpewan` | `cpe` ↔ `wan` | 5 | 8741 |
| `sr1sr2` | `cpe` sede 1 ↔ `cpe` sede 2, por Internet | 12 | 8742 |

| Puerto de BMv2 (`wan`) | Interfaz | Hacia |
| --- | --- | --- |
| 1 | `axswan` | la sede (`access`) |
| 2 | `net1` | red MPLS |
| 3 | `cpewan` | la `cpe` e Internet |

## Índice

0. [Antes de nada](#0-antes-de-nada)
1. [Preparación de la VM (una sola vez)](#1-preparación-de-la-vm-una-sola-vez)
2. [Arranque, verificación y parada](#2-arranque-verificación-y-parada)
3. [Arranque manual por partes](#3-arranque-manual-por-partes)
4. [Sedes remotas (VNX)](#4-sedes-remotas-vnx)
5. [isp1 e isp2 por gNMI](#5-isp1-e-isp2-por-gnmi)
6. [Telemetría: Prometheus y Kafka](#6-telemetría-prometheus-y-kafka)
7. [Grafana](#7-grafana)
8. [KNF y Terraform](#8-knf-y-terraform)
9. [Imágenes Docker](#9-imágenes-docker)
10. [OpenFlow en brint](#10-openflow-en-brint)
11. [QoS de G4](#11-qos-de-g4)
12. [Programa P4 sin Kubernetes](#12-programa-p4-sin-kubernetes)
13. [KNF wan con BMv2 y controlador P4](#13-knf-wan-con-bmv2-y-controlador-p4)
14. [Política SD-WAN: por dónde va cada tráfico](#14-política-sd-wan-por-dónde-va-cada-tráfico)
15. [Si algo falla](#15-si-algo-falla)

---

## 0. Antes de nada

Vale para todos los apartados:

- Terminal de la VM (`upm` / `xxxx`; `sudo` pide la misma contraseña), en la raíz del repositorio:

  ```bash
  cd ~/shared/sdnv-final/sdnv-g4-reto
  echo $SDWNS
  ```
  **Respuesta:** `rdsv`. Si sale vacío: `source ~/.bashrc`.

- Salvo que se diga otra cosa, el escenario tiene que estar arrancado con `scripts/deploy-all.sh` (apartado 2).
- Credenciales: contenedores VNX `root` / `xxxx`; isp1 e isp2 (SR Linux) `admin` / `NokiaSrl1!`; Grafana `admin` / `admin`.
- Atajo para gNMI, usado en varios apartados:

  ```bash
  GNMIC="gnmic -u admin -p NokiaSrl1! --skip-verify -e json_ietf"
  ```

Direcciones y puertos: tablas del principio. Más datos en [`datos-escenario.md`](datos-escenario.md).

---

## 1. Preparación de la VM (una sola vez)

### 1.1 microk8s, Terraform, namespace, Multus y switches OVS

**Antes:** VM recién importada, con todo parado.

```bash
bin/prepare-k8slab
source ~/.bashrc
```

**Respuesta:** termina listando las cinco redes de Multus. Comprobación:

```bash
kubectl get -n $SDWNS network-attachment-definitions
```
```
NAME         AGE
accessnet1   3d23h
accessnet2   3d23h
extnet1      3d23h
extnet2      3d23h
mplswan      3d23h
```

```bash
sudo ovs-vsctl show | grep Bridge
```
**Respuesta:** aparecen `AccessNet1`, `AccessNet2`, `ExtNet1`, `ExtNet2` y `MplsWan` (y `Internet` si Containerlab está arrancado).

### 1.2 jq (lo usa el configurador de QoS)

```bash
sudo apt install -y jq && jq --version
```
**Respuesta:** `jq-1.x`. Sin `jq`, `deploy-all.sh` se para en el paso 0.

### 1.3 iperf3 en la imagen de VNX

**Antes:** escenario VNX parado (`scripts/destroy-all.sh`).

```bash
sudo vnx --modify-rootfs /usr/share/vnx/filesystems/vnx_rootfs_lxc_ubuntu64-24.04-v025-vnxlab/
# se abre la consola: entrar como root / xxxx
apt-get update && apt-get install -y iperf3 && halt -p
```
**Respuesta:** la consola se cierra al apagarse. Con el escenario arrancado: `sudo lxc-attach -n h1 -- iperf3 --version` muestra la versión.

---

## 2. Arranque, verificación y parada

### 2.1 Arranque desde cero

**Antes:** apartado 1 hecho y nada arrancado (si queda algo, el script lo dice y pide `destroy-all.sh`).

```bash
scripts/deploy-all.sh
```

**Respuesta** (unos 3 minutos; salida completa en `capturas/us-30-deploy-all.txt`). Pasa por `==== 0/5` a `==== 5/5` y termina así:

```
null_resource.post_qos (local-exec): QoS de G4 configurada
null_resource.post_p4 (local-exec):  6 entradas en sdwan_fwd y grupo de broadcast listo
Apply complete! Resources: 18 added, 0 changed, 0 destroyed.

==== 5/5 Resumen
NAME               READY   STATUS    RESTARTS   AGE   IP
vnf-access-site1   1/1     Running   0          24s   10.1.138.26
vnf-access-site2   1/1     Running   0          24s   10.1.138.32
vnf-cpe-site1      1/1     Running   0          24s   10.1.138.31
vnf-cpe-site2      1/1     Running   0          24s   10.1.138.25
vnf-wan-site1      1/1     Running   0          24s   10.1.138.34
vnf-wan-site2      1/1     Running   0          24s   10.1.138.36

Prometheus: http://localhost:9090
Grafana: http://localhost:3000 (admin / admin; el panel se ve sin iniciar sesión)
API de Ryu (access): http://localhost:31890 (sede 1) http://localhost:31891 (sede 2)
API de Ryu (cpe): http://localhost:31892 (sede 1) http://localhost:31893 (sede 2)
Tiempo total: 3 min

Siguiente paso: scripts/verify.sh
```

Si algo falla, sale `ERROR: <qué>` y el script se para.

### 2.2 Verificación automática

**Antes:** 2.1 terminado. Nadie usando los servidores iperf3 del puerto 5201 de los hosts.

```bash
scripts/verify.sh              # unos 2 minutos
scripts/verify.sh --sin-iperf  # sin la prueba de caudal de QoS
```

**Respuesta** (`capturas/us-30-verify-tras-deploy.txt`):

```
== Pods
 CORRECTO vnf-access-site1 en Running
 ... (las seis KNF)
== Conectividad
 CORRECTO h1 -> h2 (10.20.2.2)
 CORRECTO t1 -> t2 (10.20.2.200)
 CORRECTO t1 -> voip-gw (10.20.0.254)
 CORRECTO h1 -> s1 (10.100.3.3)
 CORRECTO h1 -> 8.8.8.8
 ... (lo mismo desde la sede 2)
== TCP entre sedes
 CORRECTO h1 -> h2 por TCP (Internet)
 CORRECTO t1 -> t2 por TCP (MPLS)
 CORRECTO h2 -> h1 por TCP (Internet)
 CORRECTO t2 -> t1 por TCP (MPLS)
== isp1 e isp2 (gNMI)
 CORRECTO isp1 ethernet-1/1 = 10.100.1.254/24
 CORRECTO isp1 ethernet-1/2 = 10.100.3.1/24
 CORRECTO isp1 ruta a 10.100.2.0/24
 ... (lo mismo para isp2)
== Telemetría
 CORRECTO gNMIc UP en Prometheus
 CORRECTO hay mensajes en el topic traffic-stats
 CORRECTO hay mensajes en el topic interface-status
== OpenFlow
 CORRECTO brint de access-site1 conectado a Ryu
 ... (los cuatro brint)
== QoS de G4
 CORRECTO sede 1: colas (6,5 Mbps / 2,6 Mbps)
 CORRECTO sede 1: reglas al puerto 5005
 CORRECTO sede 2: colas (6,5 Mbps / 2,6 Mbps)
 CORRECTO sede 2: reglas al puerto 5005
 CORRECTO iperf3 sede 1: recibido 6158010 bps (3 a 6,8 Mbps)
== P4
 CORRECTO wan-site1: 6 entradas en sdwan_fwd
 CORRECTO wan-site2: 6 entradas en sdwan_fwd
== Política SD-WAN
 CORRECTO t1 -> t2 sale por MPLS (net1 de wan-site1)
 CORRECTO t1 -> voip-gw sale por MPLS (net1 de wan-site1)
 CORRECTO h1 -> h2 sale por Internet (cpewan de wan-site1)
 ... (lo mismo desde la sede 2)

TODO CORRECTO
```

Si termina con `AVISO: microk8s se ha reiniciado...`, los FALLO de pruebas con `kubectl` pueden ser falsos: esperar un minuto y repetir (D-013). Si la VM va muy cargada, el iperf de QoS puede salir por debajo de 3 Mbps sin que la QoS esté mal (D-014): repetir o mirar 11.6.

### 2.3 Parada

**Antes:** nada (si una parte ya estaba parada, sigue con las demás).

```bash
scripts/destroy-all.sh
```

**Respuesta:** pasa por `==== 1/4` a `==== 4/4` y termina con la comprobación, que tiene que salir vacía:

```
-- Pods en rdsv:
No resources found in rdsv namespace.
-- Contenedores Docker:
-- Contenedores VNX:
```

> Antes de apagar la VM, siempre `scripts/destroy-all.sh`.

---

## 3. Arranque manual por partes

Lo mismo que hace `deploy-all.sh`, por si hay que enseñarlo paso a paso o repetir solo una parte. **Antes:** apartado 1 hecho y nada arrancado.

```bash
# 1. Sedes y voip-gw
sudo vnx -f vnx/sdedge_nfv_sedes.xml -t

# 2. Internet + configuración gNMI de isp1 e isp2 (abre las consolas de isp1, isp2 y s1)
clab/sdw-clab-deploy.sh

# 3. Telemetría, fuera de ~/shared (Nota 8 de la guía, D-009)
rm -rf /home/upm/telemetria && cp -r docker /home/upm/telemetria
chmod +rx /home/upm/telemetria/prometheus /home/upm/telemetria/prometheus/prometheus.yaml
chmod -R a+rX /home/upm/telemetria/grafana
(cd /home/upm/telemetria && docker compose up -d)

# 4. KNF, QoS y tablas P4
cd tf && terraform init && terraform apply -auto-approve --var-file=dev2.tfvars && cd ..
```

**Respuesta:**
1. VNX termina sin errores y `sudo lxc-ls --running` muestra `bcg1 bcg2 h1 h2 r1 r2 t1 t2 voip-gw`.
2. Termina en `All done!` tras `Configuring isp1 via gNMI...` y `Configuring isp2 via gNMI...`.
3. `docker compose ps` muestra `gnmic`, `kafka`, `zookeeper`, `consul`, `prometheus` y `grafana` en marcha.
4. `Apply complete! Resources: 18 added` con `QoS de G4 configurada` y `6 entradas en sdwan_fwd` dos veces.

Parada manual, en orden inverso:

```bash
cd tf && terraform destroy -auto-approve --var-file=dev2.tfvars && cd ..
(cd /home/upm/telemetria && docker compose down)
(cd clab && ./sdw-clab-destroy.sh)
sudo vnx -f vnx/sdedge_nfv_sedes.xml --destroy
```

---

## 4. Sedes remotas (VNX)

**Antes:** escenario arrancado.

### 4.1 Contenedores de las sedes

```bash
sudo lxc-ls --running
```
**Respuesta:** `bcg1 bcg2 h1 h2 r1 r2 t1 t2 voip-gw`.

### 4.2 Conectividad dentro de la sede

```bash
sudo lxc-attach -n h1 -- ping -c 2 10.20.1.1      # h1 -> r1
sudo lxc-attach -n h1 -- ping -c 2 10.20.1.200    # h1 -> t1
```
**Respuesta:** `2 packets transmitted, 2 received, 0% packet loss`.

### 4.3 Hosts sin checksum offload (D-015)

```bash
sudo lxc-attach -n h1 -- ethtool -k eth1 | grep tx-checksumming
```
**Respuesta:** `tx-checksumming: off`. Lo mismo en `t1`, `h2`, `t2` y `voip-gw`. Si sale `on`, el ping entre sedes funciona pero TCP y UDP no.

### 4.4 Servidor iperf3 en los hosts

```bash
sudo lxc-attach -n h2 -- ss -ltnp | grep 5201
```
**Respuesta:** una línea `LISTEN ... *:5201 ... iperf3`. Lo usan las pruebas TCP de `verify.sh`.

---

## 5. isp1 e isp2 por gNMI

**Antes:** Containerlab arrancado (paso 2 del despliegue). Variable `GNMIC` del apartado 0.

### 5.1 Contenedores de Containerlab

```bash
sudo containerlab inspect --all
```
**Respuesta:** `clab-sdedge-nfv-internet-isp1`, `-isp2` y `-s1` en estado `running`.

### 5.2 Configuración leída por gNMI

```bash
$GNMIC -a clab-sdedge-nfv-internet-isp1:57400 get --path "/interface[name=ethernet-1/1]/subinterface[index=0]/ipv4/address"
$GNMIC -a clab-sdedge-nfv-internet-isp1:57400 get --path "/interface[name=ethernet-1/2]/subinterface[index=0]/ipv4/address"
$GNMIC -a clab-sdedge-nfv-internet-isp1:57400 get --path "/network-instance[name=default]/static-routes"
```
**Respuesta:** JSON con `"ip-prefix": "10.100.1.254/24"`, luego `"10.100.3.1/24"`, y en las rutas (`capturas/us-10-isp1-rutas.txt`):

```
"next-hop-group": "default",     "prefix": "0.0.0.0/0"
"next-hop-group": "hacia-isp2",  "prefix": "10.100.2.0/24",  "installed": true
```

Para isp2, cambiar `isp1` por `isp2`: `10.100.2.254/24`, `10.100.3.2/24` y la ruta `10.100.1.0/24` por `hacia-isp1`.

Grupos de siguiente salto:

```bash
$GNMIC -a clab-sdedge-nfv-internet-isp1:57400 get --path "/network-instance[name=default]/next-hop-groups"
```
**Respuesta:** `hacia-isp2` con `"ip-address": "10.100.3.2"` y `default` con `10.0.0.2`.

### 5.3 Lo mismo desde la CLI del router

```bash
docker exec -it clab-sdedge-nfv-internet-isp1 sr_cli
```
Dentro:
```
show interface
show network-instance default route-table
ping 10.100.2.254 network-instance default      (Ctrl+C para parar)
quit
```
**Respuesta** (`capturas/us-10-isp1-interfaces.txt` y `us-10-ping-isp1.txt`):

```
ethernet-1/1 is up ... IPv4 addr : 10.100.1.254/24 (static, preferred, primary)
ethernet-1/2 is up ... IPv4 addr : 10.100.3.1/24 (static, preferred, primary)
ethernet-1/3 is up ... IPv4 addr : 10.0.0.1/30 (static, preferred, primary)
3 ethernet interfaces are up

3 packets transmitted, 3 received, 0% packet loss
```

En isp2: `10.100.2.254/24`, `10.100.3.2/24` y `10.0.0.5/30`.

### 5.4 Conectividad desde s1

```bash
for ip in 10.100.3.1 10.100.3.2 10.100.1.254 10.100.2.254 8.8.8.8; do
  docker exec clab-sdedge-nfv-internet-s1 ping -c 2 $ip | tail -2
done
```
**Respuesta:** `2 packets transmitted, 2 received, 0% packet loss` en las cinco (`capturas/us-10-ping-s1.txt`).

### 5.5 Repetir solo la configuración gNMI

Útil para enseñar el `set` en el oral. Las plantillas son `clab/configure_ip_address.yaml` y `configure_ip_routing.yaml`; las variables, `clab/gnmi/*.yaml`.

```bash
cd clab
$GNMIC -a clab-sdedge-nfv-internet-isp1:57400 set --request-file configure_ip_address.yaml --request-vars gnmi/isp1-e1-1.yaml
$GNMIC -a clab-sdedge-nfv-internet-isp1:57400 set --request-file configure_ip_routing.yaml --request-vars gnmi/isp1-ruta.yaml
cd ..
```
**Respuesta:** JSON con `"operation": "UPDATE"` por cada ruta del fichero. Es idempotente: se puede repetir sin romper nada.

---

## 6. Telemetría: Prometheus y Kafka

**Antes:** telemetría arrancada (paso 3 del despliegue). Se edita siempre en `docker/` del repositorio; la copia de `/home/upm/telemetria` se rehace en cada arranque.

### 6.1 Contenedores y logs de gNMIc

```bash
(cd /home/upm/telemetria && docker compose ps)
docker logs gnmic 2>&1 | tail -20
```
**Respuesta:** los seis servicios `Up` (Kafka `healthy`). En el log de gNMIc, los *targets* `isp1` e `isp2` conectados y sin errores repetidos.

### 6.2 Prometheus: target gNMIc

Web: http://localhost:9090 → *Status → Targets*: job `gnmic` en **UP**. Por terminal:

```bash
curl -s localhost:9090/api/v1/targets | jq '.data.activeTargets[] | {job: .labels.job, health}'
```
**Respuesta:**
```json
{ "job": "gnmic", "health": "up" }
```

### 6.3 Prometheus: tasa de las interfaces con rate()

**Antes:** generar tráfico que pase por los dos ISP, por ejemplo de h1 a h2 (todos los hosts tienen servidor iperf3 en el 5201):

```bash
sudo lxc-attach -n h1 -- iperf3 -c 10.20.2.2 -u -b 5M -l 1200 -t 60
```

En *Graph*, escribir `in_octets` y elegir la métrica que sugiere. Consultas (si la métrica se llama distinto, cambiar solo el nombre):

```
rate(srl_nokia_interfaces_interface_statistics_in_octets{source="isp1", interface_name="ethernet-1/2"}[30s]) * 8
rate(srl_nokia_interfaces_interface_statistics_out_octets{source="isp1"}[30s]) * 8
rate(srl_nokia_interfaces_interface_statistics_in_packets{source="isp2"}[30s])
```
**Respuesta:** durante el iperf la línea de `ethernet-1/1` y `ethernet-1/2` sube a unos 5 Mbps (algo más por las cabeceras VXLAN) y baja a casi 0 al acabar. La etiqueta `source` dice el router (capturas `us-12-rate-isp1.png` y `us-12-rate-isp2.png`). El aviso que da Prometheus con `rate()` se ignora (Nota 9).

`rate(x[30s])` = cuánto sube el contador por segundo, de media en los últimos 30 s. Por 8 = de bytes a bits.

### 6.4 Kafka: topic periódico

```bash
docker exec -it kafka kafka-console-consumer.sh --bootstrap-server kafka:9092 --topic traffic-stats
```
**Respuesta:** cada 5 s, un mensaje por interfaz y router (`capturas/us-13-traffic-stats.txt`). `Ctrl+C` para salir.

```
[{"name":"traffic-stats","timestamp":...,"tags":{"interface_name":"ethernet-1/1","source":"isp2","subscription-name":"traffic-stats"},"values":{".../statistics/in-octets":"6286843",".../statistics/in-packets":"6099",...,".../statistics/out-octets":"6305485",...}}]
```

### 6.5 Kafka: topic on-change

Terminal 1:
```bash
docker exec -it kafka kafka-console-consumer.sh --bootstrap-server kafka:9092 --topic interface-status
```
Terminal 2 (provoca el cambio y lo deshace):
```bash
GNMIC2="$GNMIC -a clab-sdedge-nfv-internet-isp2:57400"
$GNMIC2 set --update-path "/interface[name=ethernet-1/2]/admin-state" --update-value disable
$GNMIC2 set --update-path "/interface[name=ethernet-1/2]/admin-state" --update-value enable
```
**Respuesta** en la terminal 1 (`capturas/us-13-interface-status.txt`):

```
[{"name":"interface-status",...,"tags":{"interface_name":"ethernet-1/2","source":"isp2",...},"values":{"/srl_nokia-interfaces:interface/admin-state":"disable"}}, {... "oper-state":"down"}]
[{"name":"interface-status",...,"values":{"/srl_nokia-interfaces:interface/admin-state":"enable"}}]
[{"name":"interface-status",...,"values":{"/srl_nokia-interfaces:interface/oper-state":"up"}}]
```

Mientras `ethernet-1/2` de isp2 está en `disable`, h1 → h2 deja de funcionar (el túnel entre sedes pasa por ahí). No olvidar el `enable`.

Para leer los mensajes que ya había: añadir `--from-beginning`. Para listar los topics:

```bash
docker exec kafka kafka-topics.sh --list --zookeeper zookeeper:2181
```
**Respuesta:** `interface-status` y `traffic-stats`.

---

## 7. Grafana

**Antes:** telemetría arrancada.

```bash
curl -s localhost:3000/api/health
```
**Respuesta:** JSON con `"database": "ok"`.

Web: http://localhost:3000 abre directamente el panel del reto, sin iniciar sesión, con la tasa de entrada y salida por interfaz de isp1 e isp2 (captura `us-32-grafana-buena.jpg`). Con tráfico del apartado 6.3, las gráficas suben. Para editar: `admin` / `admin`.

Empezar Grafana desde cero (borra su base de datos; con todo parado):

```bash
docker volume rm telemetria_grafana-data
```

---

## 8. KNF y Terraform

**Antes:** escenario arrancado.

### 8.1 Pods

```bash
kubectl get pods -n $SDWNS -o wide
```
**Respuesta:** `vnf-access-site1/2`, `vnf-cpe-site1/2` y `vnf-wan-site1/2` en `1/1 Running`.

### 8.2 Servicios y NodePorts (D-007)

```bash
kubectl get svc -n $SDWNS
```
**Respuesta:** servicios *headless* (`CLUSTER-IP None`) `vnf-access-siteX-pod`, `vnf-cpe-siteX-pod` y `vnf-wan-siteX-pod`, y los NodePort de Ryu:

```
vnf-access-site1-ryu   NodePort   ...   8080:31890/TCP
vnf-access-site2-ryu   NodePort   ...   8080:31891/TCP
vnf-cpe-site1-ryu      NodePort   ...   8080:31892/TCP
vnf-cpe-site2-ryu      NodePort   ...   8080:31893/TCP
```

### 8.3 Estado de Terraform

```bash
cd tf
terraform state list
terraform state show 'kubernetes_pod_v1.vnf_wan["site1"]'
cd ..
```
**Respuesta:** 18 recursos: 6 pods, 6 servicios *headless*, 4 servicios de Ryu, `null_resource.post_qos` y `null_resource.post_p4`.

### 8.4 Consolas de las KNF

```bash
bin/sdw-knf-consoles open 1      # access, cpe y wan de la sede 1
kubectl exec -it -n $SDWNS vnf-access-site1 -- bash
```
**Respuesta:** se abren tres terminales con *hostname* `access-1`, `cpe-1` y `wan-1`. Ahí `hostname -i` falla porque el script renombra el pod; la IP se ve con `kubectl get pods -o wide`.

### 8.5 Túneles VXLAN de cada KNF

```bash
kubectl exec -n $SDWNS vnf-access-site1 -- ip -d link show axscpe | grep vxlan
kubectl exec -n $SDWNS vnf-cpe-site1 -- ip -d link show sr1sr2 | grep vxlan
kubectl exec -n $SDWNS vnf-wan-site1 -- ip -d link show cpewan | grep vxlan
```
**Respuesta:** `vxlan id 4 ... dstport 8742` (access ↔ cpe), `vxlan id 12 remote 10.100.2.1 ... dstport 8742` (cpe1 ↔ cpe2 por Internet) y `vxlan id 5 ... dstport 8741` (cpe ↔ wan).

---

## 9. Imágenes Docker

**Antes:** Docker en la VM; para construir y subir, `docker login` con la cuenta `virginiaanton`.

### 9.1 Las imágenes llevan nuestros nombres

```bash
for i in vnf-access-of vnf-cpe-of vnf-wan-p4; do docker run --rm virginiaanton/$i cat /README.txt; done
kubectl exec -n $SDWNS vnf-wan-site1 -- cat /README.txt
```
**Respuesta**, tres veces (y una más desde el pod):
```
Reto final SDNV 2026-27 - Grupo G4
Klaudia Nicole Pietras Rys
Virginia Antón Yuste
```

### 9.2 Contenido de cada imagen

```bash
docker run --rm virginiaanton/vnf-cpe-of sh -c 'iperf3 --version | head -1; iptables --version; ls -l /vnx_config_nat'
docker run --rm virginiaanton/vnf-wan-p4 sh -c 'ls -l /p4/sdedge.json; simple_switch --version; ethtool --version'
```
**Respuesta:** versión de iperf3, `iptables v1.6.0` y `/vnx_config_nat` ejecutable; después `/p4/sdedge.json`, la versión de BMv2 y la de ethtool.

### 9.3 Ryu arranca en la imagen de access (sin Kubernetes)

```bash
docker run --rm -it --privileged virginiaanton/vnf-access-of bash
# dentro:
/usr/share/openvswitch/scripts/ovs-ctl start
ryu-manager ryu.app.rest_qos ryu.app.qos_simple_switch_13 ryu.app.rest_conf_switch > /tmp/ryu.log 2>&1 &
sleep 5; curl -s localhost:8080/qos/rules/all; echo
exit
```
**Respuesta** (`capturas/us-14-ryu-arranca.txt`): OVS arranca (`Starting ovs-vswitchd`) y la API de QoS responde `[]` (aún no hay ningún switch conectado). En `/tmp/ryu.log`: `loading app ryu.app.rest_qos`, `...qos_simple_switch_13`, `...rest_conf_switch` y `wsgi starting up on http://0.0.0.0:8080`.

### 9.4 Reconstruir la imagen de la wan

```bash
img/vnf-wan-p4/build.sh virginiaanton
docker push virginiaanton/vnf-wan-p4
```
**Respuesta:** `== 1. Compilar p4/sdedge.p4`, `== 2. Copiar...`, `== 3. Construir...` y `Imagen lista. Para subirla: docker push virginiaanton/vnf-wan-p4`.

Las de access y cpe (la de cpe se construye sobre la de access, así que va después):

```bash
docker build -t virginiaanton/vnf-access-of img/vnf-access-of && docker push virginiaanton/vnf-access-of
docker build -t virginiaanton/vnf-cpe-of img/vnf-cpe-of && docker push virginiaanton/vnf-cpe-of
```

---

## 10. OpenFlow en brint

**Antes:** escenario arrancado. Los `brint` de `access` y `cpe` están en OpenFlow 1.3, `fail-mode secure`, con Ryu local en `127.0.0.1:6633` y OVSDB en `6632` (D-001). `datapath-id`: `0000000000000010` en `access`, `0000000000000020` en `cpe` (D-008).

### 10.1 Controlador conectado

```bash
for p in access-site1 cpe-site1 access-site2 cpe-site2; do
  echo "== $p"; kubectl exec -n $SDWNS vnf-$p -- ovs-vsctl show | grep -A3 'Bridge brint'
done
```
**Respuesta** (`capturas/us-20-ovs-brint.txt`), en los cuatro:
```
Bridge brint
    Controller "tcp:127.0.0.1:6633"
        is_connected: true
    fail_mode: secure
```

### 10.2 Configuración de brint

```bash
kubectl exec -n $SDWNS vnf-access-site1 -- ovs-vsctl get bridge brint protocols other-config
kubectl exec -n $SDWNS vnf-access-site1 -- ovs-vsctl get-manager
```
**Respuesta:** `["OpenFlow13"]`, `{datapath-id="0000000000000010"}` y `ptcp:6632`.

### 10.3 Flujos de brint

```bash
kubectl exec -n $SDWNS vnf-access-site1 -- ovs-ofctl -O OpenFlow13 dump-flows brint
```
**Respuesta** (`capturas/us-21-flows-brint.txt`). Tabla 0 = QoS (`rest_qos`); tabla 1 = switch que aprende MAC (`qos_simple_switch_13`):

```
table=0, priority=1,udp,nw_dst=192.168.255.254,tp_dst=5005 actions=set_queue:1,goto_table:1
table=0, priority=1,tcp,nw_dst=192.168.255.254,tp_dst=5005 actions=set_queue:1,goto_table:1
table=0, priority=0 actions=goto_table:1
table=1, priority=1,ipv6 actions=drop
table=1, priority=1,in_port=1,dl_src=...,dl_dst=... actions=output:2     (aprendidas)
table=1, priority=1,in_port=2,dl_src=...,dl_dst=... actions=output:1     (aprendidas)
table=1, priority=0 actions=CONTROLLER:65535
```

En la `cpe` salen las mismas sin las dos reglas de la cola 1 (en G4 la `cpe` no lleva QoS, D-003).

### 10.4 Ryu visto por su API y su log

```bash
curl -s http://localhost:31890/v1.0/conf/switches; echo      # access sede 1
curl -s http://localhost:31892/v1.0/conf/switches; echo      # cpe sede 1
kubectl exec -n $SDWNS vnf-access-site1 -- grep -i 'join' /var/log/ryu.log
```
**Respuesta:** la lista con `0000000000000010` (access) o `0000000000000020` (cpe), y en el log `[QoS][INFO] dpid=0000000000000010: Join qos switch.`

Con `fail_mode: secure`, si Ryu no estuviera conectado el switch no reenviaría nada: por eso las KNF esperan a que Ryu conteste en el 8080 antes de conectar `brint`.

---

## 11. QoS de G4

Requisito: subida de la sede a 192.168.255.254 con máximo global de 6,5 Mbps y mínimo de 2.600 kbps para el puerto destino 5005. Colas HTB en `axscpe` del `brint` de `access` (D-003, D-004).

**Antes:** escenario arrancado; `jq`; iperf3 en la imagen de VNX (1.3).

### 11.1 Colas en la API de Ryu

```bash
curl -s http://localhost:31890/qos/queue/0000000000000010 | jq     # sede 2: 31891
```
**Respuesta** (`capturas/us-21-queues.json`):
```json
[{ "switch_id": "0000000000000010",
   "command_result": { "result": "success",
     "details": { "axscpe": {
       "0": { "config": { "max-rate": "6500000" } },
       "1": { "config": { "min-rate": "2600000" } } } } } }]
```

### 11.2 Reglas en la API de Ryu

```bash
curl -s http://localhost:31890/qos/rules/0000000000000010 | jq
```
**Respuesta** (`capturas/us-21-rules.json`): dos reglas, `qos_id` 1 y 2, con `"nw_dst": "192.168.255.254"`, `"tp_dst": 5005`, `"nw_proto": "UDP"` y `"TCP"`, y `"actions": [{"queue": "1"}]`.

### 11.3 Colas en OVS y en el kernel

```bash
kubectl exec -n $SDWNS vnf-access-site1 -- ovs-vsctl list qos
kubectl exec -n $SDWNS vnf-access-site1 -- tc class show dev axscpe
```
**Respuesta** (`capturas/us-14-prueba-cola.txt` y `us-21-tc-axscpe.txt`):
```
other_config : {max-rate="6500000"}
queues       : {0=..., 1=...}
type         : linux-htb

class htb 1:fffe root rate 6500Kbit ceil 6500Kbit ...
class htb 1:1 parent 1:fffe prio 0 rate 11200bit ceil 6500Kbit ...     (cola 0)
class htb 1:2 parent 1:fffe prio 0 rate 2600Kbit ceil 6500Kbit ...     (cola 1, puerto 5005)
```

### 11.4 Volver a aplicar la QoS

```bash
qos/configurar-qos.sh        # las dos sedes
qos/configurar-qos.sh 1      # solo la sede 1
```
**Respuesta:** por sede, `colas: [... "result": "success" ...]`, `regla UDP 5005: [... "QoS added. : qos_id=1"]`, `regla TCP 5005: [... "qos_id=2"]` y al final `QoS de G4 configurada`. Es idempotente: borra las reglas antes de volver a crearlas. Si Ryu no responde `success`, sale con `ERROR en <qué>`.

### 11.5 Prueba con iperf3

**Antes:** servidores en la `cpe` de la sede (`192.168.255.254` es su `brint`):

```bash
kubectl exec -n $SDWNS vnf-cpe-site1 -- sh -c "pkill iperf3; iperf3 -s -p 5005 -D; iperf3 -s -p 5006 -D"
```

UDP con paquetes de 1200 bytes para no fragmentar en los dos túneles VXLAN (D-012). El dato que vale es la línea **receiver**.

```bash
# Prueba 1: solo tráfico normal (cola 0)
sudo lxc-attach -n h1 -- iperf3 -c 192.168.255.254 -p 5006 -u -b 10M -l 1200 -t 10
# Prueba 2: solo puerto 5005 (cola 1)
sudo lxc-attach -n h1 -- iperf3 -c 192.168.255.254 -p 5005 -u -b 10M -l 1200 -t 10
# Prueba 3: los dos a la vez (dos terminales, lanzados casi a la vez)
sudo lxc-attach -n h1 -- iperf3 -c 192.168.255.254 -p 5005 -u -b 10M -l 1200 -t 10
sudo lxc-attach -n h1 -- iperf3 -c 192.168.255.254 -p 5006 -u -b 10M -l 1200 -t 10
```

**Respuesta** (`capturas/us-22-iperf.txt` y `us-22-resultados.md`):

| Prueba | Línea *receiver* |
| --- | --- |
| 1: solo 5006 | `7.20 Mbits/sec` |
| 2: solo 5005 | `6.65 Mbits/sec` |
| 3: 5005 | `4.68 Mbits/sec` (≥ 2,6) |
| 3: 5006 | `1.06 Mbits/sec` |
| 3: total | 5,74 Mbps (≤ 6,5) |

Ejemplo de final de salida:
```
[ 5] 0.00-10.00 sec  11.9 MBytes  10.0 Mbits/sec  0.000 ms  0/10416 (0%)  sender
[ 5] 0.00-10.00 sec  8.58 MBytes  7.20 Mbits/sec  3.901 ms  0/10416 (0%)  receiver
```

Cómo se lee: se envían 10 Mbps y llegan unos 6,5. Lo que pasa de 6,5 en las pruebas de un solo flujo es la cola, que sigue vaciándose después de que el emisor pare. Con congestión, el 5005 mantiene su mínimo y se lleva casi todo el sobrante por el reparto proporcional de HTB. Sin QoS llegarían unos 10 Mbps. Con la VM muy cargada los valores bajan (D-014).

Para la sede 2: `vnf-cpe-site2` y `h2`.

### 11.6 La QoS está limitando de verdad

Durante la prueba 3, antes y después:

```bash
kubectl exec -n $SDWNS vnf-access-site1 -- tc -s qdisc show dev axscpe | grep -m1 dropped
kubectl exec -n $SDWNS vnf-access-site1 -- tc -s class show dev axscpe
kubectl exec -n $SDWNS vnf-access-site1 -- ovs-ofctl -O OpenFlow13 dump-flows brint table=0
```
**Respuesta:** sube el `dropped` de la qdisc (paquetes que la cola descarta por pasar de 6,5 Mbps), suben los `Sent ... bytes` de las clases `1:1` y `1:2`, y sube `n_packets` de la regla `udp ... tp_dst=5005 actions=set_queue:1`.

Medir el caudal que llega a la `cpe` en 6 s, dentro del pod (así lo hace `verify.sh`, D-014), mientras corre un iperf:

```bash
kubectl exec -n $SDWNS vnf-cpe-site1 -- sh -c 'a=$(cat /sys/class/net/axscpe/statistics/rx_bytes); sleep 6; b=$(cat /sys/class/net/axscpe/statistics/rx_bytes); echo $(( (b-a)*8/6 )) bps'
```
**Respuesta:** un valor por debajo de 6.500.000 bps (en nuestra prueba, `6158010 bps`).

---

## 12. Programa P4 sin Kubernetes

**Antes:** solo Docker (no hace falta el escenario).

### 12.1 Compilar

```bash
docker run --rm -v $PWD/p4:/p4 p4lang/p4c p4c --target bmv2 --arch v1model -o /p4/build /p4/sdedge.p4
ls p4/build
```
**Respuesta:** sin errores; `sdedge.json` y `sdedge.p4i`.

### 12.2 Probar el programa en un BMv2 con tres puertos

`p4/test/probar-p4.sh` monta un BMv2 con tres pares veth, pone una "sede" en el puerto 1, carga `p4/test/reglas-site1.txt` y cuenta por qué puerto sale cada ping.

```bash
docker run --rm --privileged -v $PWD/p4:/p4 p4lang/behavioral-model bash /p4/test/probar-p4.sh
# con la imagen de la wan, que ya lleva el programa:
docker run --rm --privileged -e JSON=/p4/sdedge.json -v $PWD/p4/test:/p4/test virginiaanton/vnf-wan-p4 bash /p4/test/probar-p4.sh
```
**Respuesta** (`capturas/us-16-prueba-imagen.txt`):

```
RuntimeCmd: Adding entry to ternary match table sdwan_fwd ... Entry has been added with handle 0
... (handles 0 a 5)
RuntimeCmd: Creating multicast group 1
RuntimeCmd: Creating node with rid 0 , port map 1100 and lag map
RuntimeCmd: Associating node 0 to multicast group 1
== Pruebas (3 paquetes cada una)
Teléfono de la otra sede -> 10.20.2.200: MPLS (puerto 2) = 3, Internet (puerto 3) = 0 [esperado: MPLS 3, Internet 0]
PC de la otra sede       -> 10.20.2.2:   MPLS (puerto 2) = 0, Internet (puerto 3) = 3 [esperado: MPLS 0, Internet 3]
voip-gw (por su MAC)     -> 10.20.0.254: MPLS (puerto 2) = 3, Internet (puerto 3) = 0 [esperado: MPLS 3, Internet 0]
Equipo sin MAC conocida  -> 10.20.2.50:  ARP de broadcast: al menos 1 por cada puerto
```

Después, el `table_dump` y los contadores de cada entrada. `port map 1100` = puertos 2 y 3 (bits 2 y 3).

---

## 13. KNF wan con BMv2 y controlador P4

**Antes:** escenario arrancado. Puertos (D-005): 1 = `axswan` (sede), 2 = `net1` (MPLS), 3 = `cpewan` (cpe/Internet). Thrift en el 9090 dentro del pod.

Atajo:
```bash
CLI1="kubectl exec -i -n $SDWNS vnf-wan-site1 -- simple_switch_CLI --thrift-port 9090"
```

### 13.1 BMv2 en marcha con sus tres puertos

```bash
echo show_ports | $CLI1
```
**Respuesta** (`capturas/us-23-show-ports.txt`):
```
port # | iface name | status | extra info
1        axswan       UP
2        net1         UP
3        cpewan       UP
```

### 13.2 Entradas de la tabla

```bash
echo "table_num_entries sdwan_fwd" | $CLI1
echo "table_dump sdwan_fwd" | $CLI1
```
**Respuesta:** `6`, y el volcado (`capturas/us-24-table-dump.txt`), en la sede 1:

```
Dumping entry 0x0
* standard_metadata.ingress_port: TERNARY 0001 &&& 01ff
* ethernet.dstAddr              : TERNARY 000000000000 &&& 000000000000
* ipv4.dstAddr                  : TERNARY 0a1402c0 &&& ffffffc0      <- 10.20.2.192/26 (teléfonos de la sede 2)
Priority: 1
Action entry: MyIngress.forward - 02
Dumping entry 0x1   ... ethernet.dstAddr 000000000020 &&& ffffffffffff   Priority: 2   forward - 02
Dumping entry 0x2   ... ingress_port 0002 &&& 01ff                       Priority: 2   forward - 01
Dumping entry 0x3   ... ethernet.dstAddr ffffffffffff &&& ffffffffffff   Priority: 3   broadcast - 01
Dumping entry 0x4   ... ingress_port 0001 &&& 01ff                       Priority: 4   forward - 03
Dumping entry 0x5   ... ingress_port 0003 &&& 01ff                       Priority: 4   forward - 01
Dumping default entry
Action entry: MyIngress.drop -
```

En la sede 2, la entrada 0 lleva `0a1401c0` (10.20.1.192/26). En `simple_switch_CLI` gana el número de prioridad **más bajo** (D-006).

### 13.3 Grupo de broadcast

```bash
echo mc_dump | $CLI1
```
**Respuesta:** `mgrp(1)` con un nodo que tiene los puertos `2` y `3`.

### 13.4 Contadores de cada entrada

```bash
for h in 0 1 2 3 4 5; do echo "counter_read sdwan_counter $h"; done | $CLI1 | grep sdwan_counter
```
**Respuesta** (`capturas/us-24-contadores.txt`), con valores que suben con cada prueba:
```
sdwan_counter[0]= (588 bytes, 6 packets)       to-voip
sdwan_counter[1]= (378 bytes, 5 packets)       to-voip-gw
sdwan_counter[2]= (966 bytes, 11 packets)      from-mpls
sdwan_counter[3]= (42 bytes, 1 packets)        broadcast
sdwan_counter[4]= (672 bytes, 8 packets)       to-cpe
sdwan_counter[5]= (756 bytes, 10 packets)      from-cpe
```

Para ver uno subir: leer el `0`, lanzar `sudo lxc-attach -n t1 -- ping -c 3 10.20.2.200` y leerlo otra vez (sube 3 paquetes).

### 13.5 Con la tabla vacía no hay tráfico entre sedes

Demuestra que el tráfico pasa por BMv2. Corta la comunicación entre sedes de la sede 1 hasta recargar.

```bash
echo "table_clear sdwan_fwd" | $CLI1
sudo lxc-attach -n h1 -- ping -c 3 10.20.2.2     # falla
sudo lxc-attach -n h1 -- ping -c 3 8.8.8.8       # funciona: no pasa por la wan
p4/controller/p4-controller.sh 1                 # vuelve a cargar las reglas
```
**Respuesta** (`capturas/us-23-ping-sin-reglas.txt`): `3 packets transmitted, 0 received, 100% packet loss` hacia h2 y `0% packet loss` hacia 8.8.8.8. El controlador responde:

```
== Controlador P4: sede 1 (vnf-wan-site1)
 6 entradas en sdwan_fwd y grupo de broadcast listo
```

### 13.6 Volver a cargar la política

```bash
p4/controller/p4-controller.sh 1
p4/controller/p4-controller.sh 2
```
**Respuesta:** lo de 13.5 para cada sede. Es idempotente: vacía la tabla antes de cargar y solo crea el grupo de *broadcast* si no existe. Si falla, `ERROR cargando reglas en vnf-wan-siteX (N entradas)` y la salida de la CLI.

---

## 14. Política SD-WAN: por dónde va cada tráfico

**Antes:** escenario arrancado.

### 14.1 Conectividad

```bash
sudo lxc-attach -n h1 -- ping -c 3 10.20.2.2       # PC sede 2
sudo lxc-attach -n t1 -- ping -c 3 10.20.2.200     # teléfono sede 2
sudo lxc-attach -n t1 -- ping -c 3 10.20.0.254     # voip-gw
sudo lxc-attach -n h1 -- ping -c 3 10.100.3.3      # s1
sudo lxc-attach -n h1 -- ping -c 3 8.8.8.8         # Internet
```
**Respuesta:** `3 packets transmitted, 3 received, 0% packet loss` en todos (`capturas/us-20-pings.txt`). Lo mismo desde h2 y t2.

### 14.2 PCs por el túnel VXLAN de Internet

Terminal 1, en la VM (puerto del switch `Internet` hacia isp1). `-T vxlan` hace que tcpdump decodifique el VXLAN del puerto 8742:

```bash
sudo tcpdump -ni Internet-eth1 -T vxlan udp port 8742 -c 6
```
Terminal 2:
```bash
sudo lxc-attach -n h1 -- ping -c 3 10.20.2.2
```
**Respuesta** (`capturas/us-24-captura-vxlan.txt`):
```
IP 10.100.1.1.40279 > 10.100.2.1.8742: VXLAN, flags [I] (0x08), vni 12
IP 10.20.1.2 > 10.20.2.2: ICMP echo request, id 1217, seq 1, length 64
IP 10.100.2.1.40279 > 10.100.1.1.8742: VXLAN, flags [I] (0x08), vni 12
IP 10.20.2.2 > 10.20.1.2: ICMP echo reply, id 1217, seq 1, length 64
```
Entre las públicas de las dos `cpe` (10.100.1.1 ↔ 10.100.2.1), VNI 12 (`sr1sr2`), y dentro el ICMP de h1 a h2.

Con Wireshark (lo que trae la asignatura): `clab/sdw-clab-capture-traffic.sh clab-sdedge-nfv-internet-isp1 e1-2`.

### 14.3 Teléfonos por MPLS

Terminal 1:
```bash
kubectl exec -n $SDWNS vnf-wan-site1 -- tcpdump -ni net1 -c 6 icmp
```
Terminal 2:
```bash
sudo lxc-attach -n t1 -- ping -c 3 10.20.2.200
```
**Respuesta** (`capturas/us-24-tcpdump-net1.txt`), sin encapsular:
```
IP 10.20.1.200 > 10.20.2.200: ICMP echo request, id 637, seq 1, length 64
IP 10.20.2.200 > 10.20.1.200: ICMP echo reply, id 637, seq 1, length 64
```
Con `ping 10.20.0.254` se ve lo mismo hacia voip-gw. Y en la terminal 1 de 14.2 no aparece nada.

### 14.4 Por qué puerto sale de la wan (como verify.sh)

```bash
tx() { kubectl exec -n $SDWNS vnf-wan-site1 -- cat /sys/class/net/$1/statistics/tx_packets; }
a=$(tx net1); b=$(tx cpewan)
sudo lxc-attach -n t1 -- ping -c 5 -i 0.2 10.20.2.200 > /dev/null
echo "net1 (MPLS): +$(( $(tx net1) - a ))   cpewan (Internet): +$(( $(tx cpewan) - b ))"
```
**Respuesta:** `net1 (MPLS): +5` (o algo más) y `cpewan` con 0 o casi 0. Con `h1` y `10.20.2.2`, al revés.

### 14.5 Saltos

```bash
sudo lxc-attach -n h1 -- traceroute -m 5 10.20.2.2
sudo lxc-attach -n t1 -- traceroute -m 5 10.20.2.200
```
**Respuesta** (`capturas/us-24-traceroute.txt`), los mismos que en la P3.2 (los túneles y los switches no cuentan como salto):
```
1 10.20.1.1
2 10.20.0.2
3 10.20.2.2        (o 10.20.2.200)
```

### 14.6 TCP entre sedes (D-015)

```bash
sudo lxc-attach -n h1 -- iperf3 -c 10.20.2.2 -b 1M -t 2      # por Internet
sudo lxc-attach -n t1 -- iperf3 -c 10.20.2.200 -b 1M -t 2    # por MPLS
```
**Respuesta:** `iperf Done.` con las líneas `sender` y `receiver` a ~1 Mbits/sec. Si se cuelga o sale `control socket has closed unexpectedly`, revisar 4.3.

---

## 15. Si algo falla

| Síntoma | Qué mirar | Qué hacer |
| --- | --- | --- |
| `deploy-all.sh`: `quedan restos de un arranque anterior` | `kubectl get pods -n $SDWNS`, `docker ps` | `scripts/destroy-all.sh` y volver a lanzar |
| `deploy-all.sh`: `falta el switch ...` o `falta la red de Multus ...` | `sudo ovs-vsctl show`, `kubectl get net-attach-def -n $SDWNS` | `bin/prepare-k8slab` con todo parado |
| `isp1 no tiene su dirección: ha fallado la configuración gNMI` | `$GNMIC -a clab-sdedge-nfv-internet-isp1:57400 capabilities` | Esperar a que SR Linux arranque y repetir 5.5 |
| Pods en *Pending* sin eventos, `kubectl exec` que fallan, `verify.sh` con FALLO que desaparecen al repetir | `ls /var/snap/microk8s/current/var/lock/no-cert-reissue`; `grep leader-elect /var/snap/microk8s/current/args/kube-scheduler`; `uptime` | Deben existir el fichero y `--leader-elect=false` (los pone `deploy-all.sh`, D-013). Esperar a que baje la carga y repetir |
| Pods en *ContainerCreating* con `Unauthorized` tras horas con la VM parada | `kubectl describe pod -n $SDWNS <pod>` | `kubectl -n kube-system rollout restart daemonset calico-node` |
| Prometheus no arranca | `docker logs prometheus` (permisos) | Se despliega desde `/home/upm/telemetria`, nunca desde `~/shared` (D-009) |
| No hay mensajes on-change en Kafka | `docker logs gnmic` | `docker restart gnmic` cuando Kafka esté `healthy` (lo hace `deploy-all.sh`) |
| Grafana lento o la VM se satura al desplegar | `docker stats grafana` | Tiene 1 CPU y volumen propio (D-013); con todo parado, `docker volume rm telemetria_grafana-data` para empezar de cero |
| `brint` sin `is_connected: true` | `kubectl exec ... -- tail /var/log/ryu.log` | `terraform destroy` y `apply` de nuevo |
| QoS: `ERROR en colas` | `curl -s http://localhost:31890/v1.0/conf/switches` | Ryu aún no ve el switch: esperar y `qos/configurar-qos.sh` |
| Ping entre sedes bien, TCP/UDP mal | 4.3 (`tx-checksumming`) | El XML de VNX lo pone en el arranque; si se añade un host, añadirle `ethtool -K eth1 tx off` |
| Tabla P4 vacía o con otro número de entradas | 13.2 | `p4/controller/p4-controller.sh <sede>` |
| Se cambió `vnf-wan.tf` y `access`/`cpe` no llegan a la `wan` | La IP del pod `wan` ha cambiado | `terraform destroy` y `terraform apply` (no solo `apply`) |
| Si cambiara la IP de `eth0` de la VM | `kubectl` no conecta por el certificado | `sudo rm /var/snap/microk8s/current/var/lock/no-cert-reissue`, esperar a que microk8s lo rehaga y volver a crearlo |
