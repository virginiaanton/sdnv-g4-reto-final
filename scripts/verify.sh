#!/bin/bash
# Comprobación del escenario (US-31). Uso en la VM con todo desplegado.
# Uso: scripts/verify.sh [--sin-iperf]

NS=${SDWNS:-rdsv}
GNMIC="gnmic -u admin -p NokiaSrl1! --skip-verify -e json_ietf"
DPID_ACCESS=0000000000000010
FALLOS=0

# si Kubernetes no responde, las pruebas con kubectl fallarían sin que el
# escenario esté mal (D-013): se espera hasta 60 s y, si no, no se prueba nada
for i in $(seq 12); do
  kubectl get --raw /readyz > /dev/null 2>&1 && break
  [ $i -eq 12 ] && { echo "AVISO: Kubernetes no responde; espera a que se recupere y repite"; exit 1; }
  sleep 5
done
# para avisar al final si microk8s se reinicia en mitad de las pruebas
kubelite() { systemctl show -p ActiveEnterTimestampMonotonic --value snap.microk8s.daemon-kubelite; }
KUBELITE=$(kubelite)

prueba() { # $1 descripción, resto comando
  local desc="$1"; shift
  if "$@" > /dev/null 2>&1; then
    printf "  CORRECTO  %s\n" "$desc"
  else
    printf "  FALLO     %s\n" "$desc"
    FALLOS=$((FALLOS + 1))
  fi
}
ping_desde() { sudo lxc-attach -n "$1" -- ping -c 2 -W 2 "$2"; }

# el ping no basta: el checksum de ICMP siempre va completo, el de TCP y UDP no
# (D-015). Todos los hosts de VNX tienen un servidor iperf3 en el puerto 5201.
# Correcto si 2 s de TCP a 1 Mbps llegan al otro lado.
tcp_desde() { sudo lxc-attach -n "$1" -- timeout 15 iperf3 -c "$2" -b 1M -t 2 < /dev/null; }

# paquetes enviados por una interfaz de la wan de una sede
tx_wan() { kubectl exec -n $NS vnf-wan-site$1 -- cat /sys/class/net/$2/statistics/tx_packets; }

# $1 sede, $2 origen, $3 destino, $4 interfaz de la wan por la que tiene que salir
# correcto si 5 pings hacen subir al menos 5 paquetes los enviados por esa interfaz
sale_por() {
  local antes despues
  antes=$(tx_wan "$1" "$4") || return 1
  sudo lxc-attach -n "$2" -- ping -c 5 -i 0.2 -W 2 "$3" > /dev/null 2>&1 || return 1
  despues=$(tx_wan "$1" "$4") || return 1
  [ $((despues - antes)) -ge 5 ]
}

echo "== Pods"
for s in site1 site2; do
  for k in access cpe wan; do
    prueba "vnf-$k-$s en Running" \
      sh -c "kubectl get pod -n $NS vnf-$k-$s -o jsonpath='{.status.phase}' | grep -q Running"
  done
done

# tras recrear los pods, el router de cada sede puede tener en ARP la MAC del cpe antiguo
for s in site1 site2; do
  kubectl exec -n $NS vnf-cpe-$s -- ping -c 1 -W 1 192.168.255.253 > /dev/null 2>&1
done

echo "== Conectividad"
for X in 1 2; do
  Y=$((3 - X))
  prueba "h$X -> h$Y (10.20.$Y.2)" ping_desde h$X 10.20.$Y.2
  prueba "t$X -> t$Y (10.20.$Y.200)" ping_desde t$X 10.20.$Y.200
  prueba "t$X -> voip-gw (10.20.0.254)" ping_desde t$X 10.20.0.254
  prueba "h$X -> s1 (10.100.3.3)" ping_desde h$X 10.100.3.3
  prueba "h$X -> 8.8.8.8" ping_desde h$X 8.8.8.8
done

echo "== TCP entre sedes"
for X in 1 2; do
  Y=$((3 - X))
  prueba "h$X -> h$Y por TCP (Internet)" tcp_desde h$X 10.20.$Y.2
  prueba "t$X -> t$Y por TCP (MPLS)" tcp_desde t$X 10.20.$Y.200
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
  # máximo global: 10 Mbps UDP; se mide en el cpe a mitad de la prueba
  # (así no cuenta lo que la cola entrega después de que pare el emisor).
  # Las dos lecturas y la espera de 6 s van dentro del pod, en un solo
  # kubectl exec: si se cronometra desde fuera, lo que tarda cada kubectl exec
  # con la VM cargada cambia la ventana y falsea la medida (D-014).
  # La ventana se abre a los 2 s de un iperf de 20 s: aunque kubectl exec
  # tarde hasta 12 s en arrancar, los 6 s de medida caen dentro del iperf
  RXB="cat /sys/class/net/axscpe/statistics/rx_bytes"
  kubectl exec -n $NS vnf-cpe-site1 -- sh -c "pkill iperf3; iperf3 -s -p 5006 -D" > /dev/null 2>&1
  sleep 1
  sudo lxc-attach -n h1 -- iperf3 -c 192.168.255.254 -p 5006 -u -b 10M -l 1200 -t 20 > /dev/null 2>&1 &
  sleep 2
  BYTES=$(kubectl exec -n $NS vnf-cpe-site1 -- sh -c "a=\$($RXB); sleep 6; b=\$($RXB); echo \$((b - a))")
  wait
  case "$BYTES" in ''|*[!0-9]*) BYTES=0 ;; esac   # si kubectl falla, cuenta 0 y la prueba sale FALLO
  RX=$(( BYTES * 8 / 6 ))
  prueba "iperf3 sede 1: recibido $RX bps (3 a 6,8 Mbps)" \
    sh -c "[ $RX -ge 3000000 ] && [ $RX -le 6800000 ]"
fi

echo "== P4"
for s in site1 site2; do
  prueba "wan-$s: 6 entradas en sdwan_fwd" \
    sh -c "kubectl exec -n $NS vnf-wan-$s -- sh -c 'echo table_num_entries sdwan_fwd | simple_switch_CLI' | grep -oE '[0-9]+' | tail -1 | grep -qx 6"
done

echo "== Política SD-WAN"
# D-005: en la wan, net1 = MPLS y cpewan = hacia la cpe (Internet)
for X in 1 2; do
  Y=$((3 - X))
  prueba "t$X -> t$Y sale por MPLS (net1 de wan-site$X)" sale_por $X t$X 10.20.$Y.200 net1
  prueba "t$X -> voip-gw sale por MPLS (net1 de wan-site$X)" sale_por $X t$X 10.20.0.254 net1
  prueba "h$X -> h$Y sale por Internet (cpewan de wan-site$X)" sale_por $X h$X 10.20.$Y.2 cpewan
done

echo
if [ $FALLOS -eq 0 ]; then echo "TODO CORRECTO"; else echo "$FALLOS pruebas han fallado"; fi
if [ "$(kubelite)" != "$KUBELITE" ] || ! kubectl get --raw /readyz > /dev/null 2>&1; then
  echo "AVISO: microk8s se ha reiniciado o no responde durante la verificación;"
  echo "       los FALLO de pruebas con kubectl pueden no ser reales: repite"
fi
exit $FALLOS