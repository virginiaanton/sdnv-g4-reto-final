# Plan de trabajo: Reto final SDNV 2026-27, grupo G4

**Objetivo:** partir del servicio SD-WAN *sdedge* de la práctica 3.2 y modificarlo para que (1) los routers isp1 e isp2 se configuren y monitoricen con YANG/gNMI, (2) los `brint` de las KNF `access` y `cpe` sean switches OpenFlow controlados por Ryu, con la QoS del grupo configurada por su API REST, y (3) la KNF `wan` sea un switch BMv2 con un programa P4 cuyas tablas rellena un controlador. Todo debe arrancar desde cero con Terraform y scripts.

**Equipo:** Persona A, Klaudia Nicole Pietras Rys. Persona B, Virginia Antón Yuste. Si queréis cambiar el reparto, basta con cambiar los nombres aquí.

**Fuente de verdad:** las diapositivas del reto (`6_Reto-final-2026-27-v2.pdf`), la tabla de requisitos de QoS (`6_Reto-final-requisitos-QoS.pdf`) y la guía viva `doc/rdsv-final.md` del repositorio de la asignatura (última actualización vista: 30 de noviembre). Resumen en [reto-final-26-27.md](reto-final-26-27.md). Si este plan contradice el enunciado, manda el enunciado.

**Decisiones de diseño:** [decisions.md](decisions.md). Toda decisión o interpretación del enunciado lleva su entrada; la memoria se apoya en ese fichero.

**Entorno:** VM *VNXLAB2026-yang-v1* con 8 GB de RAM como mínimo y 4 CPU, en un ordenador con 16 GB como mínimo (24 GB recomendado), repositorio en `~/shared/sdnv-final/`. Datos medidos del escenario: [docs/datos-escenario.md](docs/datos-escenario.md).

**Entrega:** código y memoria antes del examen oral; el código se congela en `main` antes de entregar (US-41).

**Reparto de tareas por persona y fase:** [tareas.md](tareas.md).

**Fases y dependencias, historia por historia:** [fases.md](fases.md).

**Historias de cada persona:**
- Persona A: [historias/persona-a.md](historias/persona-a.md), red del ISP, telemetría, OpenFlow y QoS.
- Persona B: [historias/persona-b.md](historias/persona-b.md), P4, imágenes Docker, KNF `wan` y automatización.

## Cómo leer las tablas

| Marca | Significado |
| --- | --- |
| bloqueante | Otras historias esperan a esta, así que va primero |
| entrega | Al terminarla hay que avisar a la otra persona, que la necesita |
| integración | Aquí se junta el trabajo de las dos: probadlo juntas |
| Hito H*n* | Cierre de fase: despliegue desde cero y comprobación de los criterios del hito |
| Estado | `Pendiente` o `Hecho`. Se cambia con `scripts/us-done.py` (ver más abajo) |

Las horas son una estimación de trabajo efectivo, incluido depurar.

## 1. Reparto por áreas

| Persona | Área | Qué le toca | Historias |
| --- | --- | --- | --- |
| A | Red del ISP, telemetría, OpenFlow y QoS | Configuración de isp1 e isp2 por gNMI, Prometheus y Kafka, `brint` con OpenFlow, configurador y pruebas de QoS, script de verificación | [persona-a.md](historias/persona-a.md) |
| B | P4, imágenes y automatización | Repositorio y convenciones, dudas abiertas, imágenes Docker de `access`, `cpe` y `wan`, programa P4, KNF `wan` con BMv2, controlador P4, arranque y parada con un script | [persona-b.md](historias/persona-b.md) |
| Las dos | Cierre | Despliegue desde cero en las dos VM, memoria, entrega y ensayo del oral | US-33, US-40, US-41 (en este fichero) |

**Reglas del equipo:**
- Nadie integra en `main` su propio trabajo: la otra persona revisa el PR. Si la otra lleva más de 2 horas sin poder mirarlo, se integra y se le avisa.
- Cada una trabaja en sus propios ficheros (sección 3) para no pisarse en Git.
- Las convenciones de ramas y commits están en [docs/convenciones.md](docs/convenciones.md).
- Al cerrar una historia: `python3 scripts/us-done.py <número>` y una o dos líneas en la memoria.

## 2. Dudas: estado

| # | Duda | Estado |
| --- | --- | --- |
| 1 | Requisitos de QoS del grupo | Cerrada. G4: subida de la sede remota a 192.168.255.254, máximo global 6,5 Mbps y mínimo de 2.600 kbps para el puerto destino 5005 (D-003, D-004) |
| 2 | ¿Hace falta la KNF `ctrl` que menciona la sección 2.2 de la guía? Las diapositivas no la piden | Abierta. Se pregunta en el foro (US-02). Mientras tanto, el `README.txt` con nuestros nombres va en nuestras imágenes nuevas |
| 3 | La sección 4 de la guía pone *MORE DETAILS COMING SOON* | Abierta. Revisar la guía a menudo (US-02) |
| 4 | ¿Las pruebas de QoS del oral serán con UDP o con TCP? La tabla no lo dice | Abierta. Se cubren los dos (D-004) |
| 5 | ¿Dónde corre Ryu? | Cerrada. Dentro de `access` y `cpe`, como en la figura del servicio (D-001) |
| 6 | ¿Cómo se rellenan las tablas P4? | Propuesta. `simple_switch_CLI` desde un script lanzado por Terraform (D-006) |

## 3. Estructura del repositorio

Entre paréntesis, quién se encarga de cada fichero nuevo o modificado.

```
.
├── CLAUDE.md                     # contexto para Claude Code
├── plan.md                       # este fichero
├── tareas.md                     # qué hace cada persona en cada fase
├── fases.md
├── decisions.md                  # registro de decisiones
├── reto-final-26-27.md           # resumen del enunciado
├── historias/
│   ├── persona-a.md
│   └── persona-b.md
├── README.md                     # de momento el de la asignatura; el del grupo se escribe en US-30
├── bin/                          # del repositorio base (prepare-k8slab, sdw-knf-consoles)
├── clab/
│   ├── sdw-clab-deploy.sh        # (A) añade la configuración por gNMI
│   └── gnmi/                     # (A) variables de las plantillas, una por interfaz y ruta
├── docker/
│   ├── docker-compose.yaml       # (A) stack de telemetría (+ Grafana, opcional)
│   ├── gnmic-subscription.yaml   # (A)
│   └── prometheus/prometheus.yaml  # (A)
├── img/
│   ├── vnf-access-of/            # (B) OVS + Ryu + qos_simple_switch_13
│   ├── vnf-cpe-of/               # (B) lo anterior + NAT + iperf3
│   └── vnf-wan-p4/               # (B) BMv2 + programa P4 compilado
├── p4/
│   ├── sdedge.p4                 # (B)
│   └── controller/p4-controller.sh   # (B)
├── qos/
│   └── configurar-qos.sh         # (A)
├── tf/
│   ├── vnf-access.tf             # (A) brint con OpenFlow + NodePort de Ryu
│   ├── vnf-cpe.tf                # (A) igual
│   ├── vnf-wan.tf                # (B) BMv2
│   ├── post-qos.tf               # (A) lanza qos/configurar-qos.sh
│   ├── post-p4.tf                # (B) lanza el controlador P4
│   └── dev2.tfvars               # (B) el de la P3.2
├── vnx/                          # del repositorio base
├── scripts/
│   ├── deploy-all.sh             # (B) arranque completo
│   ├── destroy-all.sh            # (B) parada completa
│   ├── verify.sh                 # (A) pruebas automáticas
│   └── us-done.py                # marca historias como hechas
└── docs/
    ├── convenciones.md
    ├── datos-escenario.md        # direcciones, túneles, puertos y valores medidos
    ├── capturas/                 # salidas de comandos: us-<NN>-<qué>.txt / .png
    └── memoria/                  # borrador y PDF final
```

`post-qos.tf` y `post-p4.tf` van separados para que cada una toque solo su fichero.

## 4. Fases y dependencias

Versión detallada en [fases.md](fases.md).

```
Fase 0  Preparación                     US-00, US-01, US-02
   │
   H0: repositorio creado y escenario de partida arrancado en las dos VM
   │
Fase 1  Componentes en paralelo         A: US-10 (bloqueante) → US-11, US-12 → US-13
                                        B: US-14 (entrega), US-15 → US-16
   │
   H1: cada componente funciona por separado
   │
Fase 2  Integración en el servicio      A: US-20 (integración) → US-21 → US-22
                                        B: US-23 (integración) → US-24
   │
   H2: servicio completo desplegado con Terraform
   │
Fase 3  Automatización y verificación   B: US-30    A: US-31, US-32 (opcional)
                                        Las dos: US-33
   │
   H3: todo arranca desde cero con un script y verify.sh sale bien
   │
Fase 4  Entrega                         Las dos: US-40, US-41
   │
   Entrega
```

| Fase | Persona A | Persona B |
| --- | --- | --- |
| 0 | US-01 | US-00, US-01, US-02 |
| 1 | US-10 (bloqueante), US-11, US-12, US-13 | US-14 (entrega), US-15, US-16 |
| 2 | US-20 (integración), US-21, US-22 | US-23 (integración), US-24 |
| 3 | US-31, US-32 (opcional), US-33 | US-30, US-33 |
| 4 | US-40, US-41 | US-40, US-41 |

## 5. Hitos

En cada hito las dos destruís y volvéis a desplegar desde cero y comprobáis los criterios antes de pasar a la fase siguiente.

| Hito | Se cumple cuando… |
| --- | --- |
| H0: Arranque | Repositorio creado (US-00), escenario de partida arrancado en las dos VM (US-01), dudas enviadas al foro (US-02) |
| H1: Componentes listos | isp1 e isp2 configurados por gNMI y con conectividad (US-10, US-11); tráfico en Prometheus y notificaciones en Kafka (US-12, US-13); imágenes nuevas en Docker Hub (US-14, US-16); programa P4 compilado (US-15) |
| H2: Servicio completo | Terraform despliega `brint` con OpenFlow y QoS de G4 comprobada con iperf3 (US-20 a US-22) y `wan` con BMv2 aplicando la política de la P3.2 (US-23, US-24) |
| H3: Desde cero | `deploy-all.sh` levanta todo en una VM recién arrancada y `verify.sh` da todo correcto en las dos VM (US-30, US-31, US-33) |
| Entrega | Código congelado, memoria y código entregados, oral ensayado (US-40, US-41) |

## 6. Historias compartidas

<a id="us-33"></a>
### US-33 · Despliegue desde cero, de punta a punta

**Estado:** Pendiente · **Horas:** 3 cada una · **Depende de:** US-30, US-31

Cada una, en su VM recién arrancada: `scripts/deploy-all.sh`, después `scripts/verify.sh`, y después las pruebas que no automatiza `verify.sh` (gráficas de Prometheus, mensajes de Kafka, capturas de los caminos VXLAN y MPLS). Se apunta el tiempo total. Cada fallo se arregla antes de empezar la fase 4.

**Pruebas:** las dos VM pasan `verify.sh` sin fallos tras un despliegue desde cero; salidas en `docs/capturas/us-33-verify-A.txt` y `us-33-verify-B.txt`.

<a id="us-40"></a>
### US-40 · Memoria de resultados

**Estado:** Pendiente · **Horas:** 5 cada una · **Depende de:** US-33 (se va llenando desde la fase 1)

Entre 4 y 10 páginas, en PDF. Apartados: 1) introducción y escenario; 2) configuración y monitorización con gNMI; 3) OpenFlow y QoS; 4) P4 y controlador; 5) automatización; 6) pruebas y resultados; 7) problemas y conclusiones; 8) reparto del trabajo. Cada resultado con su figura o tabla, sacada de `docs/capturas/`. Las decisiones se resumen a partir de `decisions.md`. A prepara el esqueleto durante la fase 3; en la fase 4 cada una escribe sus apartados y la otra los revisa.

**Pruebas:** PDF de 4 a 10 páginas con los nombres de las dos en `docs/memoria/`.

<a id="us-41"></a>
### US-41 · Entrega y ensayo del oral

**Estado:** Pendiente · **Horas:** 2 cada una · **Depende de:** US-40

Congelar `main` con la etiqueta `v1.0-entrega` y entregar código y memoria antes del examen oral. Preparar `docs/chuleta-oral.md` con los comandos del examen (arranque, consultas de Prometheus, lectura de Kafka, llamadas a la API de QoS, `table_dump` y `counter_read` de BMv2, iperf3). Ensayo de 20 minutos: una arranca desde cero y la otra hace de profesora; cada una explica la parte de la otra.

**Pruebas:** entrega subida; las dos podéis contestar preguntas sobre cualquier parte.

## 7. Resumen de carga por persona

| Persona | Historias propias | Horas |
| --- | --- | --- |
| A | US-01 (2), US-10 (4), US-11 (2), US-12 (4), US-13 (2), US-20 (4), US-21 (3), US-22 (3), US-31 (3) | 27 (29 con US-32) |
| B | US-00 (1), US-01 (2), US-02 (1), US-14 (3), US-15 (6), US-16 (3), US-23 (4), US-24 (5), US-30 (4) | 29 |
| Las dos | US-33 (3), US-40 (5), US-41 (2) | 10 cada una |

El colchón está en US-32 (Grafana), que se cae del plan si hace falta.

## 8. Puntos de coordinación

| Qué | De → a | Cuándo |
| --- | --- | --- |
| Configuración de isp1 e isp2 por gNMI en `main` (B la necesita para probar la `wan` nueva) | A → B | Al terminar US-10 |
| Imágenes `vnf-access-of` y `vnf-cpe-of` en Docker Hub | B → A | Al terminar US-14, antes de que A empiece US-20 |
| `dev2.tfvars` y el servicio de la P3.2 funcionando sobre el ISP nuevo (plan B para la `wan`) | A → B | Al terminar US-11 |
| NodePorts y `datapath-id` de `brint` (los usa `verify.sh` y el configurador de QoS) | A → B | Al terminar US-20 |
| Comandos para comprobar la política P4 (los usa `verify.sh`) | B → A | Al terminar US-24 |
| `qos/configurar-qos.sh` y `p4/controller/p4-controller.sh`, para llamarlos desde `deploy-all.sh` | A y B → B | Al empezar US-30 |

## 9. Riesgos

| Riesgo | Cómo lo cubrimos |
| --- | --- |
| BMv2 no reenvía bien dentro del pod (interfaces que aún no existen al arrancar, checksums por *offload*) | Esperar a que existan `axswan`, `net1` y `cpewan` antes de lanzar `simple_switch`; `ethtool -K <if> tx off`. Plan B: la rama `plan-b-wan-ovs` (US-11) con la `wan` de la P3.2, para poder enseñar el resto en el oral |
| La imagen basada en `osrg/ryu` es antigua y le falta algo | Se prueba en US-14, antes de que A dependa de ella en US-20 (D-002) |
| `sdw-clab-deploy.sh` descarga la topología de GitHub y no usa nuestros ficheros | Cambiar las URL por rutas locales en US-10 |
| Prometheus no arranca desde `~/shared` por permisos | Copiar `docker/` a `/home/upm/telemetria` y `chmod +rx` (Nota 8 de la guía, D-009) |
| Calico deja los pods en *ContainerCreating* tras horas con la VM parada (nos pasó en la P3.2) | `kubectl -n kube-system rollout restart daemonset calico-node` |
| La guía cambia mientras trabajamos | Revisar a menudo la fecha de "Última actualización" de la guía en el GitHub de la asignatura (US-02) |
| La VM se queda sin memoria con todo arrancado (Containerlab, telemetría, BMv2 y los pods a la vez) | Dar a la VM 10 o 12 GB si el ordenador lo permite y vigilar `free -h` en US-33; si no, el laboratorio B-123 |
| Solo una sabe cómo funciona su parte | Revisión cruzada de los PR y ensayo de US-41 explicando la parte de la otra |
