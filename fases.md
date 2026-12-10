# Fases y dependencias

[Volver al plan](plan.md) · [Tareas por persona](tareas.md) · Historias: [Persona A](historias/persona-a.md) · [Persona B](historias/persona-b.md) · [Cómo leer las tablas](plan.md#cómo-leer-las-tablas)

Al cierre de cada fase hay un hito: las dos destruís el escenario, lo volvéis a desplegar desde cero y comprobáis los criterios del hito.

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

## Fase 0: Preparación

| Historia | Persona | Horas | Depende de | Marcas | Estado |
| --- | --- | --- | --- | --- | --- |
| [US-00 · Repositorio y convenciones](historias/persona-b.md#us-00) | B | 1 | — | bloqueante | Pendiente |
| [US-01 · Escenario de partida y datos del escenario](historias/persona-a.md#us-01) | A y B | 2 | — | bloqueante | Pendiente |
| [US-02 · Cerrar las dudas pendientes](historias/persona-b.md#us-02) | B | 1 | — | | Pendiente |

**H0: Arranque.** Repositorio creado con las dos como colaboradoras, escenario de partida arrancado en las dos VM con `iperf3` en la imagen de VNX, `docs/datos-escenario.md` revisado, dudas enviadas al foro.

## Fase 1: Componentes en paralelo

| Historia | Persona | Horas | Depende de | Marcas | Estado |
| --- | --- | --- | --- | --- | --- |
| [US-10 · Configuración de isp1 e isp2 por gNMI](historias/persona-a.md#us-10) | A | 4 | US-01 | bloqueante, entrega | Pendiente |
| [US-11 · Comprobación del ISP con el servicio de la P3.2](historias/persona-a.md#us-11) | A | 2 | US-10 | entrega | Pendiente |
| [US-12 · Tráfico de isp1 e isp2 en Prometheus](historias/persona-a.md#us-12) | A | 4 | US-10 | | Pendiente |
| [US-13 · Notificaciones de telemetría en Kafka](historias/persona-a.md#us-13) | A | 2 | US-12 | | Pendiente |
| [US-14 · Imágenes de access y cpe con Ryu](historias/persona-b.md#us-14) | B | 3 | US-01 | entrega | Pendiente |
| [US-15 · Programa P4 de la KNF wan](historias/persona-b.md#us-15) | B | 6 | US-01 | bloqueante | Pendiente |
| [US-16 · Imagen Docker de wan con BMv2](historias/persona-b.md#us-16) | B | 3 | US-15 | | Pendiente |

**H1: Componentes listos.** s1 llega a isp1, isp2 y 8.8.8.8, y el servicio de la P3.2 funciona sobre el ISP nuevo; Prometheus dibuja con `rate()` el tráfico de las interfaces de los dos routers; Kafka recibe notificaciones periódicas y por cambios en *topics* separados; `vnf-access-of`, `vnf-cpe-of` y `vnf-wan-p4` están en Docker Hub; `sdedge.p4` compila y sus reglas se cargan sin errores.

## Fase 2: Integración en el servicio sdedge

| Historia | Persona | Horas | Depende de | Marcas | Estado |
| --- | --- | --- | --- | --- | --- |
| [US-20 · brint de access y cpe controlados por OpenFlow](historias/persona-a.md#us-20) | A | 4 | US-11, US-14 | integración, entrega | Pendiente |
| [US-21 · Configurador de QoS de G4](historias/persona-a.md#us-21) | A | 3 | US-20 | | Pendiente |
| [US-22 · Validación de la QoS con iperf3](historias/persona-a.md#us-22) | A | 3 | US-21 | | Pendiente |
| [US-23 · KNF wan con BMv2 desplegada con Terraform](historias/persona-b.md#us-23) | B | 4 | US-11, US-16 | integración | Pendiente |
| [US-24 · Controlador P4 y política SD-WAN](historias/persona-b.md#us-24) | B | 5 | US-23 | entrega | Pendiente |

**H2: Servicio completo.** Un solo `terraform apply` despliega las tres KNF nuevas. Los `brint` tienen el controlador conectado, la QoS de G4 se cumple en las pruebas de iperf3 de las dos sedes, h1 → h2 va por el túnel VXLAN de Internet, t1 → t2 y t1 → voip-gw van por MPLS, y Internet sigue funcionando desde las dos sedes.

## Fase 3: Automatización y verificación

| Historia | Persona | Horas | Depende de | Marcas | Estado |
| --- | --- | --- | --- | --- | --- |
| [US-30 · Arranque y parada con un solo script](historias/persona-b.md#us-30) | B | 4 | US-13, US-21, US-24 | bloqueante | Pendiente |
| [US-31 · Script de verificación automática](historias/persona-a.md#us-31) | A | 3 | US-22, US-24 | | Pendiente |
| [US-32 · Panel de Grafana (opcional)](historias/persona-a.md#us-32) | A | 2 | US-12 | | Pendiente |
| [US-33 · Despliegue desde cero, de punta a punta](plan.md#us-33) | A y B | 3 | US-30, US-31 | integración | Pendiente |

**H3: Desde cero.** En una VM recién arrancada, `scripts/deploy-all.sh` lo levanta todo y `scripts/verify.sh` da todo correcto, en las dos VM.

## Fase 4: Entrega

| Historia | Persona | Horas | Depende de | Marcas | Estado |
| --- | --- | --- | --- | --- | --- |
| [US-40 · Memoria de resultados](plan.md#us-40) | A y B | 5 | US-33 | | Pendiente |
| [US-41 · Entrega y ensayo del oral](plan.md#us-41) | A y B | 2 | US-40 | | Pendiente |

**Entrega.** Código congelado con la etiqueta `v1.0-entrega`, código y memoria entregados, oral ensayado.
