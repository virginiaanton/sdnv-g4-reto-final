#!/bin/bash
# Prueba de sdedge.p4 con BMv2, sin Kubernetes (US-15).
# Se ejecuta DENTRO de un contenedor p4lang/behavioral-model que tenga montada
# la carpeta p4/ del repositorio en /p4:
#
#   docker run --rm --privileged -v $PWD/p4:/p4 p4lang/behavioral-model bash /p4/test/probar-p4.sh
#
# Para probar la imagen de la wan (US-16), que ya lleva el programa en /p4/sdedge.json:
#
#   docker run --rm --privileged -e JSON=/p4/sdedge.json -v $PWD/p4/test:/p4/test \
#     <cuenta>/vnf-wan-p4 bash /p4/test/probar-p4.sh
#
# Monta un switch BMv2 con tres puertos y una "sede" de prueba en el puerto 1,
# carga las reglas de la sede 1 y comprueba por qué puerto sale cada tráfico.

set -e
REGLAS=/p4/test/reglas-site1.txt
JSON=${JSON:-/p4/build/sdedge.json}   # programa compilado que carga BMv2
CLI="simple_switch_CLI --thrift-port 9090"

echo "== Preparación"
apt-get update -qq > /dev/null && apt-get install -y -qq iproute2 iputils-ping > /dev/null
# Sin IPv6, para que los anuncios automáticos de IPv6 no ensucien los contadores
sysctl -qw net.ipv6.conf.all.disable_ipv6=1 net.ipv6.conf.default.disable_ipv6=1

# Tres cables (pares veth): swN es el puerto N del switch; hN es el otro extremo
for i in 1 2 3; do
    ip link add sw$i type veth peer name h$i
    ip link set sw$i up
done
# h1 hace de sede 1 (como un PC 10.20.1.2) dentro de su propio espacio de red
ip netns add sede
ip link set h1 netns sede
ip netns exec sede sysctl -qw net.ipv6.conf.all.disable_ipv6=1
ip netns exec sede ip addr add 10.20.1.2/16 dev h1
ip netns exec sede ip link set h1 up
ip link set h2 up     # h2 = lo que sale por el puerto 2 (MPLS)
ip link set h3 up     # h3 = lo que sale por el puerto 3 (Internet)
# MAC conocidas, para que el ping salga sin preguntar por ARP
ip netns exec sede ip neigh add 10.20.2.200 lladdr 02:00:00:00:02:c8 dev h1   # t2
ip netns exec sede ip neigh add 10.20.2.2   lladdr 02:00:00:00:02:02 dev h1   # h2
ip netns exec sede ip neigh add 10.20.0.254 lladdr 00:00:00:00:00:20 dev h1   # voip-gw

echo "== Arrancar BMv2 con $JSON"
if [ ! -f "$JSON" ]; then
    echo "ERROR: no existe $JSON (¿falta compilar o la variable JSON es incorrecta?)"
    exit 1
fi
simple_switch -i 1@sw1 -i 2@sw2 -i 3@sw3 --thrift-port 9090 "$JSON" > /tmp/bmv2.log 2>&1 &
BMV2_PID=$!
# Esperar a que BMv2 acepte conexiones de la CLI, como mucho 20 segundos
for i in $(seq 1 20); do
    echo | $CLI > /dev/null 2>&1 && break
    if ! kill -0 $BMV2_PID 2>/dev/null; then
        echo "ERROR: simple_switch se ha parado al arrancar. Su salida:"
        cat /tmp/bmv2.log
        exit 1
    fi
    sleep 1
done
echo | $CLI > /dev/null 2>&1 || { echo "ERROR: BMv2 no responde tras 20 s. Su salida:"; cat /tmp/bmv2.log; exit 1; }

echo "== Cargar las reglas de la sede 1"
$CLI < $REGLAS

rx() { cat /sys/class/net/$1/statistics/rx_packets; }
prueba() {   # $1 = qué se prueba, $2 = destino, $3 = resultado esperado
    local a2 a3
    a2=$(rx h2); a3=$(rx h3)
    ip netns exec sede ping -c 3 -i 0.2 -W 1 "$2" > /dev/null 2>&1 || true
    sleep 1
    echo "$1 -> $2: MPLS (puerto 2) = $(( $(rx h2) - a2 )), Internet (puerto 3) = $(( $(rx h3) - a3 ))   [esperado: $3]"
}

echo "== Pruebas (3 paquetes cada una)"
prueba "Teléfono de la otra sede" 10.20.2.200 "MPLS 3, Internet 0"
prueba "PC de la otra sede      " 10.20.2.2   "MPLS 0, Internet 3"
prueba "voip-gw (por su MAC)    " 10.20.0.254 "MPLS 3, Internet 0"
prueba "Equipo sin MAC conocida " 10.20.2.50  "ARP de broadcast: al menos 1 por cada puerto"

echo "== Entradas de la tabla"
echo "table_dump sdwan_fwd" | $CLI
echo "== Contadores de cada entrada (handle 0 a 5, en el orden del fichero de reglas)"
for h in 0 1 2 3 4 5; do echo "counter_read sdwan_counter $h"; done | $CLI
