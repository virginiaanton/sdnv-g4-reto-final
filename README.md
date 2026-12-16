# Despliegue SD-WAN sobre K8S mediante Terraform

Arquitectura SD-WAN de laboratorio con VNFs ejecutándose como *pods* en
Kubernetes y orquestadas con Terraform.  
En este **Caso A**, el controlador SDN **Ryu** está **embebido en `vnf-wan`** y
se establecen **túneles VXLAN entre sedes**.  
El tráfico VoIP se enruta por la red corporativa MPLS simulada, mientras que el
tráfico entre PCs cruza Internet con NAT.

## 🗺️ Arquitectura

- **Dos sedes remotas** (site1, site2) con hosts: `h1/h2` (PC) y `t1/t2` (teléfonos IP).
- **VNFs por sede**: `vnf-access`, `vnf-cpe`, `vnf-wan` (con OVS + Ryu embebido).
- **Backhaul**: túneles **VXLAN** entre sedes; **MPLS/MetroEthernet** para tráfico corporativo.
- **Internet simulado** mediante `isp1` y `isp2` con **NAT** para alcanzar destinos públicos (p. ej., 8.8.8.8).

<img alt="image" src="doc/img/global-arch-tun.png" />

## 📂 Estructura del repositorio

```
.
├── variables.tf        # definición de parámetros de configuración
├── locals.tf           # valores útiles para el despliegue
├── vnf-access.tf       # despliegue de vnf-access
├── vnf-cpe.tf          # despliegue de vnf-cpe
├── vnf-wan.tf          # despliegue de vnf-wan con controlador ryu
├── ryu-flows.sh        # inyección automática de reglas vía REST
```

## 🚀 Arranque del escenario completo

Requisito, una sola vez por VM: `bin/prepare-k8slab` (instala microk8s y Terraform, y crea el namespace `rdsv`, Multus y los switches OVS).

Desde cualquier carpeta del repositorio:

```bash
scripts/deploy-all.sh     # arranca todo desde cero (unos 3 minutos)
scripts/verify.sh         # comprueba el escenario: tiene que terminar en "TODO CORRECTO"
scripts/destroy-all.sh    # lo para todo, en orden inverso
```

`deploy-all.sh` hace, en este orden:

0. Comprobaciones previas: microk8s, switches OVS, redes de Multus y `jq`. Si queda algo de un arranque anterior, se para y pide lanzar antes `destroy-all.sh`.
1. Sedes remotas y `voip-gw` con VNX (`vnx/sdedge_nfv_sedes.xml`).
2. Internet con Containerlab y configuración de `isp1` e `isp2` por gNMI.
3. Telemetría con Docker Compose (gNMIc, Kafka, Prometheus y Grafana), copiada a `/home/upm/telemetria`.
4. KNF `access`, `cpe` y `wan` con Terraform (`tf/dev2.tfvars`), que además aplica la QoS de G4 y carga las tablas P4.
5. Resumen con las direcciones de los servicios.

Si un paso falla, el script se para con `ERROR:` y dice cuál.

`verify.sh` imprime CORRECTO o FALLO por cada prueba: pods, conectividad (ping y TCP entre sedes), `isp1` e `isp2` por gNMI, telemetría, OpenFlow, QoS (con una prueba de iperf3), tablas P4 y política SD-WAN. Con `--sin-iperf` se salta la prueba de iperf3. Si termina con un `AVISO` de que microk8s se ha reiniciado, los FALLO de las pruebas con `kubectl` pueden no ser reales: hay que repetir.

| Servicio | Dirección |
| --- | --- |
| Prometheus | http://localhost:9090 |
| Grafana | http://localhost:3000 (el panel se ve sin iniciar sesión; para editar, `admin` / `admin`) |
| API de Ryu en `access` | http://localhost:31890 (sede 1), http://localhost:31891 (sede 2) |
| API de Ryu en `cpe` | http://localhost:31892 (sede 1), http://localhost:31893 (sede 2) |

Para ver tráfico en Grafana, por ejemplo de h1 a h2 (pasa por `isp1` e `isp2`; todos los hosts tienen un servidor iperf3 en el puerto 5201):

```bash
sudo lxc-attach -n h1 -- iperf3 -c 10.20.2.2 -u -b 5M -l 1200 -t 60
```

Los problemas que nos encontramos y cómo están resueltos están en [`decisions.md`](decisions.md) (D-013 a D-015).

Instalación rápida del servicio "corpcpe" para site 1:

```
cd tf
terraform init
terraform apply --var-file=dev1.tfvars
```
