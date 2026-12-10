# Datos del escenario

[Volver al plan](../plan.md) · Historia: [US-01](../historias/persona-a.md#us-01)

Valores de la P3.2 y de la guía del reto. Se revisan en US-01 contra lo que se ve en la VM y se corrigen aquí si no coinciden. Los marcados con *(cambia)* pueden ser distintos en cada despliegue.

## 1. Direcciones (sede X = 1 o 2)

| Equipo | Dirección | Red |
| --- | --- | --- |
| hX | 10.20.X.2 | LAN de la sede |
| tX | 10.20.X.200 | LAN de la sede |
| rX | 10.20.X.1 (LAN), 10.20.0.X (corporativa), 192.168.255.253 (Internet) | |
| bcgX | 10.255.0.2 | AccessNetX |
| `access` de la sede X | 10.255.0.1 (`netX`) | AccessNetX |
| `cpe` de la sede X | 192.168.255.254 (`brint`), 10.100.X.1 (`netX`, pública) | ExtNetX |
| ispX | 10.100.X.254 (`ethernet-1/1`), 10.100.3.X (`ethernet-1/2`) | ExtNetX, Internet |
| ispX hacia el NAT | 10.0.0.1/30 (isp1) y 10.0.0.5/30 (isp2) en `ethernet-1/3` | enlace con la VM |
| s1 | 10.100.3.3 | Internet |
| voip-gw | 10.20.0.254, MAC 00:00:00:00:00:20 | MplsWan |
| IP `eth0` de los pods | *(cambia)*: se buscan por su servicio *headless* (`getent hosts vnf-access-siteX-pod`) | red de Calico |

Interfaces de Multus: `access` y `cpe` usan `netX` (`net2` en la sede 2); `wan` usa siempre `net1`.

## 2. Túneles VXLAN

| Túnel | Extremos | VNI | Puerto UDP | Bridge |
| --- | --- | --- | --- | --- |
| `vxlan1` | bcg ↔ access | 1 | 4789 | `brwan` |
| `vxlan2` | bcg ↔ access | 2 | 8742 | `brint` |
| `axswan` | access ↔ wan | 3 | 4788 | `brwan` / BMv2 puerto 1 |
| `axscpe` | access ↔ cpe | 4 | 8742 | `brint` (aquí van las colas de G4) |
| `cpewan` | cpe ↔ wan | 5 | 8741 | `brwan` / BMv2 puerto 3 |
| `sr1sr2` | cpe1 ↔ cpe2, por Internet | 12 | 8742 | `brwan` de `cpe` |

## 3. Puertos de servicio

| Servicio | Dónde | Puerto |
| --- | --- | --- |
| gNMI de isp1 e isp2 | `clab-sdedge-nfv-internet-ispX` | 57400 |
| Prometheus | VM | 9090 |
| Grafana (opcional) | VM | 3000 |
| Kafka | contenedor `kafka` | 9092 |
| API REST de Ryu en `access` | NodePort | 31890 / 31891 (D-007) |
| API REST de Ryu en `cpe` | NodePort | 31892 / 31893 (D-007) |
| Thrift de BMv2 | dentro del pod `wan` | 9090 |

## 4. Credenciales

| Sistema | Usuario / contraseña |
| --- | --- |
| VM | `upm` / `xxxx` |
| Contenedores VNX | `root` / `xxxx` |
| Nokia SR Linux (isp1, isp2) | `admin` / `NokiaSrl1!` |

## 5. Valores medidos

Se rellena durante US-01 y US-12: nombres exactos de las métricas en Prometheus, versión de BMv2 de la imagen, MAC de las interfaces de isp1, etc.

| Valor | Dónde se ve | Valor medido |
| --- | --- | --- |
| Nombre de la métrica de bytes de entrada | Prometheus | |
| Nombre de la métrica de bytes de salida | Prometheus | |
| Versión de `simple_switch` | `simple_switch --version` | |
| Ruta de `ryu/app` en la imagen de `access` | `python -c "import ryu, os; print(os.path.dirname(ryu.__file__))"` | |
