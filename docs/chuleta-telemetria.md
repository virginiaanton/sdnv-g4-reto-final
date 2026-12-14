# Chuleta de telemetría (US-12 y US-13)

## Arrancar (en la VM, fuera de ~/shared por la Nota 8)
```shell
rm -rf /home/upm/telemetria && cp -r ~/shared/sdnv-final/sdnv-g4-reto/docker /home/upm/telemetria
chmod +rx /home/upm/telemetria/prometheus /home/upm/telemetria/prometheus/prometheus.yaml
cd /home/upm/telemetria && docker compose up -d
docker logs -f gnmic        # ver que conecta con isp1 e isp2
```

## Prometheus (http://localhost:9090)
1. Status → Targets: el job `gnmic` tiene que salir UP.
2. En Graph, escribir `in_octets` y elegir la métrica que sugiere (anotar el nombre exacto en docs/datos-escenario.md).
3. Consultas para el oral (cambiar el nombre si la métrica se llama distinto):
```
rate(srl_nokia_interfaces_interface_statistics_in_octets{source="isp1", interface_name="ethernet-1/2"}[30s]) * 8
rate(srl_nokia_interfaces_interface_statistics_out_octets{source="isp1"}[30s]) * 8
rate(srl_nokia_interfaces_interface_statistics_in_packets{source="isp2"}[30s])
```
`rate()` = cuánto sube el contador por segundo de media en la ventana `[30s]`. Por 8 = de bytes a bits.
El aviso que sale con rate() se ignora (Nota 9).

## Kafka
```shell
docker exec -it kafka kafka-console-consumer.sh --bootstrap-server kafka:9092 --topic traffic-stats
docker exec -it kafka kafka-console-consumer.sh --bootstrap-server kafka:9092 --topic interface-status
```
Provocar un cambio de estado (en otra terminal) y volver a dejarlo:
```shell
GNMIC="gnmic -u admin -p NokiaSrl1! --skip-verify -a clab-sdedge-nfv-internet-isp2:57400"
$GNMIC set --update-path "/interface[name=ethernet-1/2]/admin-state" --update-value disable
$GNMIC set --update-path "/interface[name=ethernet-1/2]/admin-state" --update-value enable
```
En `interface-status` aparecen mensajes con `"source": "isp2"`.
