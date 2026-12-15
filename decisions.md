# Reto final SDNV (G4): registro de decisiones

La memoria tiene que explicar qué hicimos y por qué, sobre todo donde hemos adaptado o interpretado el enunciado. Una entrada por decisión. Nunca se borra una entrada: si una decisión cambia, la vieja pasa a *Sustituida por D-xxx*.

Estado: **Propuesta** · **Aceptada** · **Sustituida**

## Plantilla

```
### D-xxx Título
- Fecha / autora:
- Estado:
- Contexto: qué problema o ambigüedad del enunciado
- Opciones consideradas:
- Decisión:
- Por qué:
- Consecuencias: a qué afecta (ficheros, pruebas, la otra persona)
```

---

### D-001 Ryu dentro de access y cpe, no en una KNF aparte
- Fecha / autora: 10/12/2026 / equipo
- Estado: Aceptada
- Contexto: el reto pide sustituir los `brint` de `access` y `cpe` por switches OpenFlow y gestionar la QoS con la API REST de Ryu. La sección 4 de la guía tiene comentado un texto antiguo que hablaba de una KNF `ctrl` con Ryu.
- Opciones consideradas: un Ryu dentro de cada KNF; o una KNF `ctrl` que controle todos los switches.
- Decisión: un Ryu dentro de `access` y otro dentro de `cpe`, con `rest_qos`, `qos_simple_switch_13` y `rest_conf_switch`, como en la P1.2.
- Por qué: es lo que dibuja la figura del servicio en las diapositivas. Ryu habla con su OVS por `127.0.0.1` (OpenFlow en el 6633, OVSDB en el 6632), así que no hay que abrir esos puertos entre pods. Desde fuera solo se usa la API REST.
- Consecuencias: las imágenes de `access` y `cpe` llevan Ryu (US-14). Cada KNF publica su API en un NodePort (D-007).

### D-002 Imagen base de access y cpe
- Fecha / autora: 10/12/2026 / equipo
- Estado: Propuesta (se valida en US-14)
- Contexto: las imágenes de la asignatura para `access` y `cpe` no traen Ryu.
- Opciones consideradas: `FROM educaredes/vnf-wan`, que ya trae OVS, Ryu y `curl`; o `FROM ubuntu:20.04` con `openvswitch-switch`, `python3-pip` y `pip install ryu eventlet==0.30.2`.
- Decisión: `FROM educaredes/vnf-wan`, más `qos_simple_switch_13.py`. La de `cpe` se construye sobre la de `access` (como en el repositorio base) y añade `iptables`, `iperf3` y `vnx_config_nat`.
- Por qué: esa imagen ya funcionó con Ryu en la P3.2.
- Consecuencias: si falla algo en US-14, se usa la alternativa y se actualiza esta entrada.

### D-003 Dónde se aplica la QoS de G4
- Fecha / autora: 10/12/2026 / equipo
- Estado: Aceptada
- Contexto: G4 limita la subida (sede remota → 192.168.255.254): máximo global 6,5 Mbps y mínimo de 2.600 kbps para el puerto destino 5005. El enunciado dice que la QoS va entre `access` y `cpe`, pero no en qué puerto.
- Opciones consideradas: colas en el puerto `axscpe` de `brint` de `access`; o en el `brint` de `cpe`.
- Decisión: colas HTB en **`axscpe`**, el puerto de `brint` de `access` por el que sale el tráfico hacia la `cpe`.
  ```
  h1 → r1 → bcg1 ──vxlan2──▶ [access: brint] ──axscpe──▶ [cpe: brint] → 192.168.255.254
                                           ▲
                                    aquí van las colas
  ```
- Por qué: una cola solo controla lo que sale por un puerto. En la `cpe`, 192.168.255.254 es la dirección del propio bridge (puerto interno), donde no tiene sentido poner colas.
- Consecuencias: el `brint` de la `cpe` también pasa a OpenFlow (lo pide el reto), pero en G4 no lleva colas. Para la bajada (grupos G11 a G20) habría que ponerlas en el `axscpe` de la `cpe`.

### D-004 Parámetros de las colas y reglas
- Fecha / autora: 10/12/2026 / equipo
- Estado: Propuesta (se ajusta tras US-22)
- Contexto: la tabla de requisitos da el máximo global y el mínimo para el puerto 5005, pero no el protocolo ni qué hacer con el resto del tráfico.
- Decisión:

  | Elemento | Valor |
  | --- | --- |
  | Puerto y tipo | `axscpe`, `linux-htb` |
  | Máximo global | 6.500.000 bps |
  | Cola 0 (por defecto) | `max_rate` 6.500.000 |
  | Cola 1 (puerto 5005) | `min_rate` 2.600.000 |
  | Reglas a la cola 1 | IPv4 destino 192.168.255.254, UDP puerto destino 5005; y lo mismo con TCP |

- Por qué: dos reglas, UDP y TCP, porque la tabla no dice el protocolo y en el oral pueden probar cualquiera.
- Consecuencias: `qos/configurar-qos.sh` (US-21) y las pruebas de US-22.

### D-005 Numeración de puertos de BMv2
- Fecha / autora: 10/12/2026 / equipo
- Estado: Aceptada
- Contexto: el programa P4 tiene que hacer lo mismo que las reglas OpenFlow de la `wan` en la P3.2.
- Decisión: 1 = `axswan`, 2 = `net1` (MPLS), 3 = `cpewan`, los mismos números que los puertos OpenFlow de la P3.2.
- Por qué: las reglas se traducen una a una y la tabla de equivalencia de la memoria queda clara.
- Consecuencias: `simple_switch -i 1@axswan -i 2@net1 -i 3@cpewan` en `vnf-wan.tf` (US-23).

### D-006 Cómo se rellenan las tablas P4
- Fecha / autora: 10/12/2026 / equipo
- Estado: ACeptada (12/12/2026, comprobado en US-15 y US-16)
- Contexto: el reto pide "utilizar un controlador para poblar las tablas del programa P4".
- Opciones consideradas: un script que carga las reglas con `simple_switch_CLI` (Thrift); o un controlador con P4Runtime (`simple_switch_grpc` y `p4runtime-shell`).
- Decisión: script `p4/controller/p4-controller.sh <sede>` que genera las reglas de la sede y las carga con `kubectl exec ... simple_switch_CLI`. Lo lanza `tf/post-p4.tf`. P4Runtime solo si sobra tiempo.
- Por qué: no hay que instalar nada en la VM ni abrir puertos, y el riesgo es menor con el plazo que tenemos.
- Consecuencias: en `simple_switch_CLI` gana la entrada con el número de prioridad MÁS BAJO
  (comprobado con `p4/test/probar-p4.sh`: un paquete a 10.20.2.200 casa con `to-voip`, prioridad 1,
  y con `to-cpe`, prioridad 4, y sale por MPLS). Las reglas usan 1 = más importante y 4 = menos.
  El controlador de US-24 tiene que usar el mismo sentido. En P4Runtime sería al revés.

### D-007 NodePorts
- Fecha / autora: 10/12/2026 / equipo
- Estado: Propuesta
- Decisión:

  | Servicio | Sede 1 | Sede 2 |
  | --- | --- | --- |
  | API REST de Ryu en `access` | 31890 | 31891 |
  | API REST de Ryu en `cpe` | 31892 | 31893 |
  | Thrift de BMv2 en `wan` (solo si hace falta desde la VM) | 31990 | 31991 |

- Consecuencias: desaparecen los NodePort 31880 y 31881 (Ryu de la `wan` de la P3.2).

### D-008 datapath-id de los brint
- Fecha / autora: 10/12/2026 / equipo
- Estado: Propuesta
- Decisión: `access` = `0000000000000010`; `cpe` = `0000000000000020`. Iguales en las dos sedes.
- Por qué: cada Ryu solo ve su propio switch, así que no hay conflicto, y los scripts no dependen de la sede.

### D-009 Telemetría fuera de ~/shared
- Fecha / autora: 10/12/2026 / equipo
- Estado: Aceptada
- Contexto: Prometheus no arranca desde la carpeta compartida por permisos (Nota 8 de la guía).
- Decisión: el script copia `docker/` a `/home/upm/telemetria` y da permisos de lectura y ejecución a `prometheus/` y `prometheus.yaml`.
- Consecuencias: se edita siempre en el repositorio; la copia se rehace en cada arranque.

### D-010 Topics de Kafka
- Fecha / autora: 10/12/2026 / equipo
- Estado: Aceptada
- Contexto: cada tipo de suscripción va a un *topic* distinto; se pueden compartir entre routers si se identifica el origen.
- Decisión: `traffic-stats` (periódicas, cada 5 s) e `interface-status` (*on-change*), compartidos por isp1 e isp2. El router se identifica por la etiqueta de origen del formato `event` de gNMIc.
- Por qué: son los *topics* que ya crea `docker-compose.yaml`.

### D-011 Partes opcionales
- Fecha / autora: 10/12/2026 / equipo
- Estado: Aceptada
- Decisión: solo Grafana (US-32), y solo si al empezar la fase 3 todo lo mínimo funciona.
- Por qué: es un servicio más en `docker-compose.yaml`; el resto de opcionales (OpenFlow en `brg`, balanceo con P4, IPv6) no caben en el plazo.

### D-012 Tamaño de los paquetes en las pruebas de iperf3
- Fecha / autora: 10/12/2026 / equipo
- Estado: Propuesta
- Contexto: el tráfico de la sede viaja dentro de dos túneles VXLAN (bcg → access y access → cpe).
- Decisión: UDP con `-l 1200`.
- Por qué: con el tamaño por defecto los paquetes se fragmentarían o se perderían y las medidas no valdrían.

### D-013 microk8s no rehace sus certificados al cambiar las IPs
- Fecha / autora: 15/12/2026 / equipo
- Estado: Propuesta
- Contexto: tras añadir Grafana, `deploy-all.sh` dejaba las KNF en *Pending* y `verify.sh` daba fallos que al repetir desaparecían. El servicio `apiserver-kicker` de microk8s compara cada 5 s las IPs de la VM (`hostname -I`) con las de su certificado; si cambian, rehace el certificado, reinicia Kubernetes y mata los contenedores de todos los pods. Containerlab añade y quita IPs en cada arranque y parada (`172.20.20.1`, `10.0.0.2`, `10.0.0.6`): solo el 15/12 pasó 17 veces. Con la VM cargada, Kubernetes no se recuperaba a tiempo (*leader election* perdida, scheduler sin arrancar).
  Con eso resuelto quedaba una segunda causa: justo después de desplegar, la CPU se satura. Grafana era lo que más gastaba, porque en cada despliegue creaba su base de datos desde cero (826 migraciones). dqlite tardaba más de 30 s en responder, el controller-manager perdía la elección de líder y kubelite (un solo proceso con todo Kubernetes) se cerraba unos 5 minutos.
- Opciones consideradas: quitar carga a la VM (Grafana al final, menos healthchecks de Kafka); evitar la regeneración con el fichero `no-cert-reissue` que microk8s comprueba antes de rehacer los certificados; alargar aún más los plazos de la elección de líder (microk8s ya usa 60 s / 30 s); o desactivarla.
- Decisión:
  - `deploy-all.sh` crea `/var/snap/microk8s/current/var/lock/no-cert-reissue`.
  - `deploy-all.sh` añade `--leader-elect=false` a `args/kube-controller-manager` y `args/kube-scheduler` si falta, y reinicia kubelite solo esa vez.
  - Grafana guarda su base de datos en el volumen `grafana-data` (sobrevive a `docker compose down`) y está limitado a 1 CPU.
  - `deploy-all.sh` espera a que Grafana responda antes de Terraform y, después, a que los pods estén *Ready*.
  - `verify.sh` no empieza si Kubernetes no responde y avisa si microk8s se reinicia durante las pruebas.
- Por qué: ataca las causas y no el síntoma. `kubectl` usa `10.0.2.15:16443`, que ya está en el certificado, así que no hace falta rehacerlo. Con un solo nodo no hay a quién ceder el liderazgo, así que la elección no aporta nada y solo sirve para tumbar kubelite cuando la VM va lenta. Probado el 15/12: con la opción, kubelite arranca en 6 s y el scheduler coloca pods.
- Consecuencias: si cambiara la IP de `eth0` de la VM, habría que borrar el fichero para que microk8s rehaga el certificado (y volver a crearlo después). Para empezar Grafana desde cero: `docker volume rm telemetria_grafana-data` con todo parado. Afecta a `scripts/deploy-all.sh`, `scripts/verify.sh` y `docker/docker-compose.yaml`.

### D-014 Medida del iperf3 de `verify.sh` dentro del pod
- Fecha / autora: 15/12/2026 / equipo
- Estado: Aceptada
- Contexto: la prueba del máximo global de QoS (US-31) daba valores muy distintos con la misma configuración: 3,4, 6,5, 6,6 y 9,2 Mbps. Con 9,2 Mbps salía FALLO aunque la QoS estaba bien: en el `access` de la sede 1, `tc -s qdisc show dev axscpe` tenía la cola HTB con techo de 6500 Kbit y había descartado 6656 paquetes en ese iperf, con unos 5,8 Mbps de media. Por `axscpe` no podían pasar 9,2 Mbps.
  La causa era la forma de medir. `verify.sh` leía `rx_bytes` de `axscpe` en el `cpe` con dos `kubectl exec` separados, tomaba la hora fuera del pod y dividía entre los 6 s de espera. Con la VM cargada (*load average* de 40 a 60), cada `kubectl exec` tardaba un tiempo distinto (medido: 1,1 s y 0,5 s). Si la segunda lectura se retrasa 2,5 s más que la primera, se cuentan 8,5 s de tráfico y se dividen entre 6: los 6,5 Mbps reales salen como 9,2. En sentido contrario, la medida sale por debajo (3,4 Mbps).
- Opciones consideradas: cronometrar cada `kubectl exec` y corregir con lo que tarda; medir con los contadores de `tc` en el `access`; o hacer las dos lecturas y la espera dentro del pod, en un solo `kubectl exec`.
- Decisión: un solo `kubectl exec` en `vnf-cpe-site1` que lee `rx_bytes`, espera 6 s, vuelve a leer y devuelve la diferencia. La ventana se abre a los 2 s de un iperf de 20 s. El rango aceptado sigue siendo de 3 a 6,8 Mbps.
- Por qué: el retraso de `kubectl` solo desplaza el principio de la ventana, no cambia su duración. Probado el 15/12: 4,53 Mbps dentro del pod, frente a 4,8 Mbps que contó `tc` en el `access` en el mismo iperf.
  Primero se usó la ventana a los 4 s de un iperf de 15 s, pero con la VM cargada `kubectl exec` tardaba tanto en arrancar que parte de la ventana caía después del iperf: midió 2,8 y 3,1 Mbps cuando `tc` contaba 5,8 de media. Con 20 s y apertura a los 2 s, `kubectl exec` puede tardar hasta 12 s sin que la ventana se salga del iperf.
- Consecuencias:
  - Afecta a `scripts/verify.sh`.
  - Para comprobar a mano si la QoS limita, lo más fiable es mirar `dropped` en `kubectl exec -n rdsv vnf-access-site1 -- tc -s qdisc show dev axscpe` antes y después de un iperf.
  - Con la VM tan cargada, el iperf solo llega a unos 4,5 Mbps, aunque el techo es 6,5. Si la VM va aún más justa, podría bajar de 3 Mbps y dar un FALLO que tampoco sería de la QoS.

### D-015 Hosts de las sedes sin *checksum offload*
- Fecha / autora: 15/12/2026 / equipo
- Estado: Aceptada
- Contexto: el TCP y el UDP entre las sedes no funcionaban, aunque los pings sí, así que `verify.sh` salía todo CORRECTO. Un iperf3 de h1 a h2 se colgaba o daba `control socket has closed unexpectedly`.
  Capturando en h1, h2 y en los pods `wan` y `cpe` de las dos sedes se vio que:
  - el SYN de h1 llegaba bien a h2;
  - la respuesta de h2 (SYN-ACK) recorría todo el camino (wan2 → cpe2 → túnel `sr1sr2` → cpe1 → wan1), pero casi siempre con el checksum TCP mal: `0x175a`, el mismo valor "a medio hacer" con el que sale de h2. h1 la descartaba.
  La causa: con *checksum offload*, el kernel del host deja el checksum de TCP y UDP pendiente para que lo complete la tarjeta. Los veth, OVS y los túneles VXLAN conservan ese estado, y BMv2 (la `wan`) lee y reenvía los paquetes tal cual, así que nadie lo completa. Lo que ya hace `vnf-wan.tf` (offload desactivado en las interfaces del pod `wan`) solo afecta a lo que transmite ese pod, no a lo que le llega de las sedes. El ICMP no se ve afectado porque su checksum siempre se calcula completo.
- Opciones consideradas:
  - recalcular los checksums de TCP y UDP en el programa P4 (más complejo, y más trabajo para BMv2);
  - desactivar el offload en las `access` y `cpe` (sus imágenes no traen `ethtool`; habría que rehacerlas);
  - desactivar el offload en los routers r1 y r2;
  - desactivarlo en los hosts que generan el tráfico.
- Decisión: `ethtool -K eth1 tx off` en el `exec seq="on_boot"` de h1, t1, h2, t2 y voip-gw en `vnx/sdedge_nfv_sedes.xml`. `verify.sh` añade pruebas TCP (iperf3 de 2 s a 1 Mbps) de h1 ↔ h2 (Internet) y t1 ↔ t2 (MPLS), con los servidores iperf3 que ya tienen todos los hosts en el puerto 5201.
- Por qué: es el cambio más pequeño y se aplica donde nace el problema, en los hosts. Probado el 15/12:
  - con el offload activado, el TCP de h1 a h2 falla (se agota el tiempo) y de 4 conexiones conecta 1;
  - sin offload conecta 5 de 5, la prueba TCP pasa en 2 s y un iperf3 UDP de 5 Mbps recibe 4,1 Mbps.
- Consecuencias:
  - Afecta a `vnx/sdedge_nfv_sedes.xml` y `scripts/verify.sh`.
  - Si se añade otro host a las sedes, también necesita la línea de `ethtool`.
  - Tráfico que nazca en otro sitio y cruce la `wan` (por ejemplo, desde r1 o r2) seguiría expuesto.
  - Las pruebas TCP dependen del servidor iperf3 del puerto 5201: si alguien está usando ese servidor a la vez, darían FALLO.
