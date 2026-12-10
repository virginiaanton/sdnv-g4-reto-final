# Tareas por persona y fase

[Volver al plan](plan.md) · [Fases](fases.md) · Detalle de cada historia: [Persona A](historias/persona-a.md) · [Persona B](historias/persona-b.md)

Persona A: Klaudia Nicole Pietras Rys. Persona B: Virginia Antón Yuste.

Resumen de quién hace qué en cada fase. Los pasos y las pruebas de cada historia están en el fichero de cada persona (enlace en el título). Al terminar una historia: `python3 scripts/us-done.py <número>`, que actualiza esta tabla, `fases.md` y el fichero de la persona.

## Vista rápida

| Fase | Persona A | Persona B | Hito |
| --- | --- | --- | --- |
| 0 Preparación | Escenario de partida | Repositorio, escenario de partida, dudas al foro | H0 |
| 1 Componentes en paralelo | ISP por gNMI, Prometheus, Kafka | Imágenes con Ryu, programa P4, imagen BMv2 | H1 |
| 2 Integración en el servicio | `brint` con OpenFlow, QoS de G4 | `wan` con BMv2, controlador P4 | H2 |
| 3 Automatización y verificación | `verify.sh`, Grafana (opcional) | `deploy-all.sh` y `destroy-all.sh` | H3 |
| 4 Entrega | Memoria, entrega, ensayo | Memoria, entrega, ensayo | Entrega |

## Fase 0: Preparación

| Persona | Historia | Horas | Estado |
| --- | --- | --- | --- |
| B | [US-00 · Repositorio y convenciones](historias/persona-b.md#us-00) | 1 | Pendiente |
| A y B | [US-01 · Escenario de partida y datos del escenario](historias/persona-a.md#us-01) | 2 cada una | Pendiente |
| B | [US-02 · Cerrar las dudas pendientes](historias/persona-b.md#us-02) | 1 | Pendiente |

## Fase 1: Componentes en paralelo

| Persona | Historia | Horas | Estado |
| --- | --- | --- | --- |
| A | [US-10 · Configuración de isp1 e isp2 por gNMI](historias/persona-a.md#us-10) | 4 | Pendiente |
| A | [US-11 · Comprobación del ISP con el servicio de la P3.2](historias/persona-a.md#us-11) | 2 | Pendiente |
| A | [US-12 · Tráfico de isp1 e isp2 en Prometheus](historias/persona-a.md#us-12) | 4 | Pendiente |
| A | [US-13 · Notificaciones de telemetría en Kafka](historias/persona-a.md#us-13) | 2 | Pendiente |
| B | [US-14 · Imágenes de access y cpe con Ryu](historias/persona-b.md#us-14) | 3 | Pendiente |
| B | [US-15 · Programa P4 de la KNF wan](historias/persona-b.md#us-15) | 6 | Pendiente |
| B | [US-16 · Imagen Docker de wan con BMv2](historias/persona-b.md#us-16) | 3 | Pendiente |

Entregas entre las dos en esta fase: A pasa a B la configuración del ISP en `main` (US-10) y el servicio de la P3.2 funcionando sobre él (US-11); B pasa a A las imágenes `vnf-access-of` y `vnf-cpe-of` (US-14) antes de que A empiece US-20.

## Fase 2: Integración en el servicio sdedge

| Persona | Historia | Horas | Estado |
| --- | --- | --- | --- |
| A | [US-20 · brint de access y cpe controlados por OpenFlow](historias/persona-a.md#us-20) | 4 | Pendiente |
| A | [US-21 · Configurador de QoS de G4](historias/persona-a.md#us-21) | 3 | Pendiente |
| A | [US-22 · Validación de la QoS con iperf3](historias/persona-a.md#us-22) | 3 | Pendiente |
| B | [US-23 · KNF wan con BMv2 desplegada con Terraform](historias/persona-b.md#us-23) | 4 | Pendiente |
| B | [US-24 · Controlador P4 y política SD-WAN](historias/persona-b.md#us-24) | 5 | Pendiente |

Las dos tocáis Terraform, pero en ficheros distintos: A en `vnf-access.tf`, `vnf-cpe.tf` y `post-qos.tf`; B en `vnf-wan.tf` y `post-p4.tf`. Al final de la fase, probad juntas un `terraform apply` con todo.

## Fase 3: Automatización y verificación

| Persona | Historia | Horas | Estado |
| --- | --- | --- | --- |
| B | [US-30 · Arranque y parada con un solo script](historias/persona-b.md#us-30) | 4 | Pendiente |
| A | [US-31 · Script de verificación automática](historias/persona-a.md#us-31) | 3 | Pendiente |
| A | [US-32 · Panel de Grafana (opcional)](historias/persona-a.md#us-32) | 2 | Pendiente |
| A y B | [US-33 · Despliegue desde cero, de punta a punta](plan.md#us-33) | 3 cada una | Pendiente |

## Fase 4: Entrega

| Persona | Historia | Horas | Estado |
| --- | --- | --- | --- |
| A y B | [US-40 · Memoria de resultados](plan.md#us-40) | 5 cada una | Pendiente |
| A y B | [US-41 · Entrega y ensayo del oral](plan.md#us-41) | 2 cada una | Pendiente |

## Carga total

| Persona | Horas propias | Horas compartidas | Total |
| --- | --- | --- | --- |
| A | 27 (29 con Grafana) | 10 | 37 (39) |
| B | 29 | 10 | 39 |
