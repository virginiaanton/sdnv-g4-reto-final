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
