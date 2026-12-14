#!/bin/bash
# Comprobación del escenario (US-31). Uso en la VM con todo desplegado.
# Uso: scripts/verify.sh [--sin-iperf]

NS=${SDWNS:-rdsv}
GNMIC="gnmic -u admin -p NokiaSrl1! --skip-verify"
DPID_ACCESS=0000000000000010
FALLOS=0

prueba() {   # $1 descripción, resto comando
    local desc="$1"; shift
    if "$@" > /dev/null 2>&1; then
        printf "  CORRECTO  %s\n" "$desc"
    else
        printf "  FALLO     %s\n" "$desc"
        FALLOS=$((FALLOS + 1))
    fi
}
ping_desde() { sudo lxc-attach -n "$1" -- ping -c 2 -W 2 "$2"; }

echo "== Pods"
for s in site1 site2; do
    for k in access cpe wan; do
        prueba "vnf-$k-$s en Running" \
            sh -c "kubectl get pod -n $NS vnf-$k-$s -o jsonpath='{.status.phase}' | grep -q Running"
    done
done

echo "== Conectividad"
for X in 1 2; do
    Y=$((3 - X))
    prueba "h$X -> h$Y (10.20.$Y.2)"           ping_desde h$X 10.20.$Y.2
    prueba "t$X -> t$Y (10.20.$Y.200)"         ping_desde t$X 10.20.$Y.200
    prueba "t$X -> voip-gw (10.20.0.254)"      ping_desde t$X 10.20.0.254
    prueba "h$X -> s1 (10.100.3.3)"            ping_desde h$X 10.100.3.3
    prueba "h$X -> 8.8.8.8"                    ping_desde h$X 8.8.8.8
done

echo "== isp1 e isp2 (gNMI)"
for X in 1 2; do
    R=clab-sdedge-nfv-internet-isp$X:57400
    prueba "isp$X ethernet-1/1 = 10.100.$X.254/24" \
        sh -c "$GNMIC -a $R get --path '/interface[name=ethernet-1/1]/subinterface[index=0]/ipv4/address' | grep -q 10.100.$X.254/24"
    prueba "isp$X ethernet-1/2 = 10.100.3.$X/24" \
        sh -c "$GNMIC -a $R get --path '/interface[name=ethernet-1/2]/subinterface[index=0]/ipv4/address' | grep -q 10.100.3.$X/24"
    Y=$((3 - X))
    prueba "isp$X ruta a 10.100.$Y.0/24" \
        sh -c "$GNMIC -a $R get --path '/network-instance[name=default]/static-routes' | grep -q 10.100.$Y.0/24"
done

echo "== Telemetría"
prueba "gNMIc UP en Prometheus" \
    sh -c "curl -s localhost:9090/api/v1/targets | grep -q '\"health\":\"up\"'"
for t in traffic-stats interface-status; do
    prueba "hay mensajes en el topic $t" \
        sh -c "docker exec kafka kafka-console-consumer.sh --bootstrap-server kafka:9092 --topic $t --from-beginning --max-messages 1 --timeout-ms 10000 | grep -q source"
done

echo "== OpenFlow"
for s in site1 site2; do
    for k in access cpe; do
        prueba "brint de $k-$s conectado a Ryu" \
            sh -c "kubectl exec -n $NS vnf-$k-$s -- ovs-vsctl show | grep -A2 'Bridge brint' | grep -q 'is_connected: true'"
    done
done

echo "== QoS de G4"
for X in 1 2; do
    RYU=http://localhost:$((31889 + X))
    prueba "sede $X: colas (6,5 Mbps / 2,6 Mbps)" \
        sh -c "curl -s $RYU/qos/queue/$DPID_ACCESS | grep -q 6500000 && curl -s $RYU/qos/queue/$DPID_ACCESS | grep -q 2600000"
    prueba "sede $X: reglas al puerto 5005" \
        sh -c "curl -s $RYU/qos/rules/$DPID_ACCESS | grep -q 5005"
done
if [ "$1" != "--sin-iperf" ]; then
    # máximo global: 10 Mbps UDP -> <= 6,5 Mbps
    kubectl exec -n $NS vnf-cpe-site1 -- sh -c "pkill iperf3; iperf3 -s -p 5006 -D" > /dev/null 2>&1
    RX=$(sudo lxc-attach -n h1 -- iperf3 -c 192.168.255.254 -p 5006 -u -b 10M -l 1200 -t 10 -J 2>/dev/null \
        | jq '(.end.sum.bits_per_second // 0) * (1 - (.end.sum.lost_percent // 0) / 100)')
    prueba "iperf3 sede 1: recibido ${RX%.*} bps <= 6,7 Mbps" \
        sh -c "[ \"\$(echo '$RX > 0 && $RX <= 6700000' | bc)\" = 1 ]"
fi

echo "== P4"
for s in site1 site2; do
    prueba "wan-$s: tabla sdwan_fwd con entradas" \
        sh -c "kubectl exec -n $NS vnf-wan-$s -- sh -c 'echo table_dump sdwan_fwd | simple_switch_CLI' | grep -q 'Dumping entry'"
done

echo
if [ $FALLOS -eq 0 ]; then echo "TODO CORRECTO"; else echo "$FALLOS pruebas han fallado"; fi
exit $FALLOS
