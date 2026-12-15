# CLAUDE.md

Este fichero le da a Claude Code el contexto necesario para trabajar en este repositorio. Léelo entero antes de empezar.

## Qué es

Reto final de la asignatura SDNV (Redes Definidas por Software y Virtualización de Redes), UPM, curso 2026-27. Grupo G4: Klaudia Nicole Pietras Rys (persona A) y Virginia Antón Yuste (persona B).

Partimos del servicio SD-WAN *sdedge* de la práctica 3.2 (KNF `access`, `cpe` y `wan` en microk8s, desplegadas con Terraform) y lo modificamos para que:
1. isp1 e isp2 (Nokia SR Linux en Containerlab) se configuren por gNMI y se monitoricen con gNMIc, Prometheus y Kafka;
2. los `brint` de `access` y `cpe` sean switches OpenFlow controlados por Ryu, con la QoS del grupo configurada por la API REST de Ryu;
3. la KNF `wan` sea un switch BMv2 con un programa P4, cuyas tablas rellena un controlador;
4. todo arranque desde cero con Terraform y scripts.

El resumen del enunciado está en `reto-final-26-27.md`. Si algo de este repositorio contradice el enunciado original (diapositivas, tabla de QoS y `doc/rdsv-final.md`), manda el enunciado.

No es un proyecto de software con compilación ni pruebas unitarias. El trabajo es Terraform, Dockerfiles, P4, YAML de gNMIc y scripts de shell que se ejecutan contra el escenario de la VM. Toda la documentación está en español, y lo nuevo también se escribe en español.

## Cómo trabajar con nosotras (léelo primero)

Queremos hacer el trabajo nosotras y entender cada configuración, porque en el examen oral nos pueden preguntar cualquier parte.

- Cuando pidamos algo, haz lo mínimo que lo resuelve. No arregles, reorganices ni "mejores" otras cosas. Si ves algo, menciónalo en una línea y déjalo.
- Cuando algo falle, ayúdanos a diagnosticar: qué mirar y por qué, qué comando lanzar después y qué significa su salida. No lo arregles salvo que lo pidamos.
- Explica el porqué (encaminamiento, túneles VXLAN, OpenFlow, tablas P4, qué hace cada campo), no solo el qué.
- Antes de crear ficheros nuevos fuera de lo previsto en `plan.md` (sección 3), pregunta.
- Cada historia es de una persona (`tareas.md`). No toques ficheros de la otra persona sin decirlo.

## Documentos del proyecto (léelos y mantenlos al día)

- `plan.md`: objetivo, reparto por áreas, reglas del equipo, dudas abiertas, estructura del repositorio con la dueña de cada fichero (sección 3), fases, hitos H0 a H3, historias compartidas (US-33, US-40, US-41), puntos de coordinación y riesgos.
- `tareas.md`: qué historia hace cada persona en cada fase, con horas y estado.
- `fases.md`: todas las historias por fase, con persona, horas, dependencias, marcas y estado, y los criterios de cada hito.
- `historias/persona-a.md` y `historias/persona-b.md`: cada historia completa, con su contexto, los pasos, los ficheros y las **Pruebas** (cómo se comprueba que está lista).
  - A: gNMI de isp1 e isp2, telemetría, `brint` con OpenFlow, QoS de G4, `scripts/verify.sh`, Grafana (opcional).
  - B: repositorio, dudas abiertas, imágenes Docker de `access`, `cpe` y `wan`, programa P4, `wan` con BMv2, controlador P4, `scripts/deploy-all.sh` y `destroy-all.sh`.
- `decisions.md`: registro de decisiones. Toda decisión de diseño o interpretación del enunciado lleva una entrada `### D-0NN Título` con la plantilla del principio, numerada después de la última. Nunca se borra una entrada: la vieja pasa a *Sustituida por D-xxx*. Cuando tomes o propongas una decisión, añade o actualiza su entrada.
- `reto-final-26-27.md`: resumen del enunciado.
- `docs/datos-escenario.md`: direcciones, túneles VXLAN, puertos, credenciales y valores medidos en el escenario.
- `docs/convenciones.md`: ramas, commits y PR.
- `docs/capturas/us-<NN>-<qué>.txt` o `.png`: salidas de comandos y capturas que demuestran las **Pruebas** de cada historia. Son la base de la memoria.
- `docs/memoria/`: borrador y PDF final de la memoria (US-40).

Para marcar una historia como hecha (o deshacerlo) en todos los sitios donde aparece (`tareas.md`, `fases.md`, el fichero de la persona y la línea **Estado:** de la historia):

```shell
python3 scripts/us-done.py 10          # US-10 -> Hecho
python3 scripts/us-done.py --undo 10   # vuelve a Pendiente
```

Las historias se numeran por fase: US-0x es la fase 0, US-1x la fase 1, y así. Los huecos entre números son a propósito, para añadir historias sin renumerar.

## Estado del repositorio

El código de partida es el del repositorio de la asignatura, `educaredes/terraform-sdwan`, copiado sin su historial:

- `bin/`: `prepare-k8slab` (instala microk8s y Terraform, crea el namespace `rdsv`, Multus y los switches OVS) y `sdw-knf-consoles` (abre consolas en los pods; se lanza desde la raíz del repositorio).
- `vnx/sdedge_nfv_sedes.xml`: sedes remotas (h, t, r, bcg) y voip-gw. `vnx/sdedge_nfv.xml` es el escenario completo de la P3.2; en el reto no se usa.
- `clab/`: Internet simulada con Containerlab (isp1, isp2 y s1), plantillas gNMIc `configure_ip_address.yaml` y `configure_ip_routing.yaml`, y scripts de despliegue, consolas y captura.
- `docker/`: stack de telemetría (gNMIc, Kafka, Zookeeper, Consul, Prometheus) y el esqueleto `gnmic-subscription.yaml`.
- `img/`: Dockerfiles de las KNF de la P3.2 (`vnf-access`, `vnf-cpe`, `vnf-wan`).
- `tf/`: Terraform de la P3.2 (`vnf-access.tf`, `vnf-cpe.tf`, `vnf-wan.tf.classic_sw`, `vnf-wan.tf.openflow_sw`, `post-deployment.tf.openflow_sw`, `ryu-flows.sh`, `variables.tf`, `locals.tf`, `dev1.tfvars`) y nuestro `dev2.tfvars`.
- `json/`: reglas OpenFlow de Ryu para la `wan` de la P3.2. Son la referencia para las reglas P4.
- `doc/`: enunciados de la asignatura (`rdsv-p32.md` y la guía viva del reto, `rdsv-final.md`).

Previsto pero aún sin escribir: `clab/gnmi/`, `img/vnf-access-of/`, `img/vnf-cpe-of/`, `img/vnf-wan-p4/`, `p4/`, `qos/`, `tf/post-qos.tf`, `tf/post-p4.tf`, `scripts/deploy-all.sh`, `scripts/destroy-all.sh`, `scripts/verify.sh` y el `README.md` del grupo (lo escribe B en US-30).

## Qué hay que desplegar

Detalle en `historias/` y `decisions.md`. Lo esencial:

- **isp1 e isp2 por gNMI** (US-10): isp1 `ethernet-1/1` 10.100.1.254/24 y `ethernet-1/2` 10.100.3.1/24, ruta 10.100.2.0/24 vía 10.100.3.2; isp2 `ethernet-1/1` 10.100.2.254/24 y `ethernet-1/2` 10.100.3.2/24, ruta 10.100.1.0/24 vía 10.100.3.1. Con `gnmic set` y las plantillas, dentro de `clab/sdw-clab-deploy.sh`.
- **Telemetría** (US-12, US-13): un *target* por router; estadísticas de `/interface[name=*]/statistics` cada 5 s a Prometheus y al *topic* `traffic-stats`; `oper-state` y `admin-state` en *on-change* al *topic* `interface-status` (D-010). Se despliega desde `/home/upm/telemetria`, no desde `~/shared` (D-009).
- **OpenFlow en `brint`** (US-20): Ryu dentro de `access` y `cpe` (D-001) con `ryu.app.rest_qos`, `ryu.app.qos_simple_switch_13` y `ryu.app.rest_conf_switch`; `brint` en OpenFlow 1.3, `fail-mode secure`, controlador `tcp:127.0.0.1:6633`, OVSDB en `ptcp:6632`. `datapath-id`: `access` 0x10, `cpe` 0x20 (D-008). API REST por NodePort: `access` 31890/31891, `cpe` 31892/31893 (D-007). `brwan` no cambia.
- **QoS de G4** (US-21, D-003, D-004): subida de la sede a 192.168.255.254. Colas `linux-htb` en el puerto `axscpe` del `brint` de `access`: máximo global 6.500.000 bps; cola 0 `max_rate` 6.500.000; cola 1 `min_rate` 2.600.000; reglas UDP y TCP con destino 192.168.255.254, puerto 5005, a la cola 1.
- **P4 en `wan`** (US-15, US-23, US-24): BMv2 con puertos 1 = `axswan`, 2 = `net1` (MPLS), 3 = `cpewan` (D-005). Tabla ternaria con las seis reglas de la P3.2 (en `historias/persona-b.md`, US-15) y grupo de *broadcast* {2, 3}. Las reglas las carga `p4/controller/p4-controller.sh` con `simple_switch_CLI` (D-006).
- **Política resultante:** PCs (h) entre sedes por el túnel VXLAN de Internet (`sr1sr2`, VNI 12); teléfonos (t) y voip-gw (10.20.0.254) por MPLS; Internet por la `cpe` con NAT.

## Entorno

- VM *VNXLAB2026-yang-v1* (8 GB de RAM como mínimo, 4 CPU), carpeta compartida en `/home/upm/shared`.
- Repositorio en `~/shared/sdnv-final/sdnv-g4-reto`. Al ser una carpeta compartida, Git pide `git config --global --add safe.directory /home/upm/shared/sdnv-final/sdnv-g4-reto`.
- Credenciales: VM `upm`/`xxxx`; contenedores VNX `root`/`xxxx`; SR Linux `admin`/`NokiaSrl1!`.
- Antes de apagar la VM hay que parar el escenario. No se apaga con todo en marcha.

Arranque manual hasta que exista `scripts/deploy-all.sh`:

```shell
cd ~/shared/sdnv-final/sdnv-g4-reto
bin/prepare-k8slab                 # una sola vez por VM, con todo parado
source ~/.bashrc && echo $SDWNS    # rdsv
sudo vnx -f vnx/sdedge_nfv_sedes.xml -t
cd clab && ./sdw-clab-deploy.sh && cd ..
rm -rf /home/upm/telemetria && cp -r docker /home/upm/telemetria
chmod +rx /home/upm/telemetria/prometheus /home/upm/telemetria/prometheus/prometheus.yaml
(cd /home/upm/telemetria && docker compose up -d)
cd tf && terraform init && terraform apply --var-file=dev2.tfvars
```

Parada, en orden inverso:

```shell
cd ~/shared/sdnv-final/sdnv-g4-reto/tf && terraform destroy --var-file=dev2.tfvars
(cd /home/upm/telemetria && docker compose down)
cd ../clab && ./sdw-clab-destroy.sh
cd ../vnx && sudo vnx -f sdedge_nfv_sedes.xml --destroy
```

Comandos útiles:

```shell
kubectl get pods -n $SDWNS -o wide
bin/sdw-knf-consoles open 1                           # consolas de las KNF de la sede 1
kubectl exec -it -n $SDWNS vnf-access-site1 -- bash
clab/sdw-clab-capture-traffic.sh clab-sdedge-nfv-internet-isp1 e1-2
gnmic -a clab-sdedge-nfv-internet-isp1:57400 -u admin -p NokiaSrl1! --skip-verify get --path /interface
```

## Convenciones de Git (`docs/convenciones.md`)

- No se trabaja directamente en `main`. Una rama por historia: `us-<NN>-<descripcion>`.
- Commits: `US-<NN>: <qué se hizo, en presente>`.
- PR con título `US-<NN> · <título>`, con las **Pruebas** de la historia copiadas y marcadas. Lo revisa e integra la otra persona. *Squash and merge*.
- Nunca se suben `*.tfstate*`, `.terraform/` ni `p4/build/`.
- Antes de cada commit con Terraform: `terraform fmt -recursive` y `terraform validate`.

## Trampas conocidas

- `clab/sdw-clab-deploy.sh` descarga la topología y los `isp*.cfg` de GitHub. Hay que cambiarlo a los ficheros locales, o ignora nuestros cambios (US-10).
- Prometheus no arranca desde `~/shared` por permisos (Nota 8 de la guía).
- El aviso de Prometheus al usar `rate()` con métricas de gNMIc se puede ignorar (Nota 9).
- Si se cambia `vnf-wan.tf` sin `terraform destroy`, el pod `wan` cambia de IP y `access` y `cpe` siguen apuntando a la vieja: `destroy` y `apply`.
- Tras horas con la VM parada, Calico puede dejar los pods en *ContainerCreating* con `Unauthorized`: `kubectl -n kube-system rollout restart daemonset calico-node`.
- Con `fail-mode secure`, si Ryu no ha arrancado, `brint` no reenvía nada: hay que esperar a Ryu antes de conectar el bridge.
- La cola de QoS solo controla lo que sale por un puerto: por eso va en `axscpe` de `access` y no en la `cpe` (D-003).
- `iperf3` no viene en la imagen de VNX; se instala con `vnx --modify-rootfs` (US-01). En las pruebas, UDP con `-l 1200` para no fragmentar en los túneles (D-012).
- En `simple_switch_CLI`, el sentido de las prioridades de las entradas ternarias es distinto al de P4Runtime: comprobarlo antes de escribir reglas (D-006).
- BMv2 dentro del pod: esperar a que existan `axswan`, `net1` y `cpewan` antes de lanzar `simple_switch` y desactivar el *offload* con `ethtool -K <if> tx off`. Eso no basta: BMv2 reenvía sin completar el checksum de TCP y UDP que llega a medio hacer de los hosts, así que h1, t1, h2, t2 y voip-gw arrancan con `ethtool -K eth1 tx off` (D-015). El ping no lo detecta; las pruebas TCP de `verify.sh` sí.
- En las consolas de los pods `hostname -i` falla porque `sdw-knf-consoles` los renombra; la IP se ve con `kubectl get pods -o wide`.
- microk8s rehace sus certificados cada vez que cambian las IPs de la VM (clab las cambia en cada arranque y parada), y al hacerlo reinicia Kubernetes y mata todos los pods: pods en *Pending* sin eventos y `kubectl exec` que fallan en `verify.sh`. `deploy-all.sh` lo evita creando `/var/snap/microk8s/current/var/lock/no-cert-reissue` (D-013).
- Si la VM se satura (p. ej. justo tras desplegar), kubelite pierde la elección de líder y se cierra entero unos 5 minutos: `verify.sh` da FALLO falsos. `deploy-all.sh` añade `--leader-elect=false` a `args/kube-controller-manager` y `args/kube-scheduler`, y Grafana guarda su base de datos en el volumen `grafana-data` para no recrearla en cada despliegue (D-013).
- No medir caudal con dos `kubectl exec` cronometrados desde fuera: con la VM cargada cada uno tarda distinto y la medida sale falseada (9,2 Mbps con una cola de 6,5). Las dos lecturas y la espera van dentro del pod; para saber si la QoS limita, mirar `dropped` en `tc -s qdisc show dev axscpe` del `access` (D-014).
