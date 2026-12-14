#!/bin/bash
# QoS de G4 (D-003, D-004): subida a 192.168.255.254, máx. 6,5 Mbps,
# mín. 2600 kbps al puerto 5005. Colas en axscpe del brint de access.
# Uso: qos/configurar-qos.sh [1|2]   (sin argumento: las dos sedes)

set -e
DPID=0000000000000010            # brint de access (D-008)
DESTINO=192.168.255.254
MAX_GLOBAL=6500000               # bps
MIN_5005=2600000                 # bps

# sale con error si Ryu no responde success
ok() {
    local respuesta="$1" que="$2"
    echo "   $que: $respuesta"
    if ! echo "$respuesta" | jq -e '[.. | .result? // empty] | length > 0 and all(. == "success")' > /dev/null; then
        echo "ERROR en $que" >&2
        exit 1
    fi
}

configurar_sede() {
    local sede=$1
    local RYU=http://localhost:$((31889 + sede))     # 31890 sede 1, 31891 sede 2
    echo "== Sede $sede ($RYU)"

    # esperar a Ryu
    for i in $(seq 1 60); do
        curl -s $RYU/qos/rules/$DPID | grep -q "$DPID" && break
        echo "   ...esperando a Ryu y al switch $DPID"
        sleep 2
    done

    # OVSDB del pod (necesita set-manager ptcp:6632)
    curl -s -X PUT -d '"tcp:127.0.0.1:6632"' $RYU/v1.0/conf/switches/$DPID/ovsdb_addr
    sleep 2

    # cola 0: resto; cola 1: puerto 5005
    ok "$(curl -s -X POST -d "{\"port_name\": \"axscpe\", \"type\": \"linux-htb\", \"max_rate\": \"$MAX_GLOBAL\",
        \"queues\": [{\"max_rate\": \"$MAX_GLOBAL\"}, {\"min_rate\": \"$MIN_5005\"}]}" \
        $RYU/qos/queue/$DPID)" "colas"

    # reglas a la cola 1 (se borran antes para no duplicar)
    curl -s -X DELETE -d '{"qos_id": "all"}' $RYU/qos/rules/$DPID > /dev/null
    for proto in UDP TCP; do
        ok "$(curl -s -X POST -d "{\"match\": {\"nw_dst\": \"$DESTINO\", \"nw_proto\": \"$proto\", \"tp_dst\": \"5005\"},
            \"actions\": {\"queue\": \"1\"}}" $RYU/qos/rules/$DPID)" "regla $proto 5005"
    done
}

if [ -n "$1" ]; then
    configurar_sede "$1"
else
    configurar_sede 1
    configurar_sede 2
fi
echo "QoS de G4 configurada"
