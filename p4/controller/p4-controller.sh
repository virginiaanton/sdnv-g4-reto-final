#!/bin/bash
# Controlador P4 (US-24): carga la política SD-WAN en la wan de una sede.
# PCs -> Internet (cpe); teléfonos de la otra sede y voip-gw -> MPLS (D-006)
# Uso: p4/controller/p4-controller.sh <1|2>

set -e
SEDE=${1:?Uso: $0 <1|2>}
OTRA=$((3 - SEDE))
NS=${SDWNS:-rdsv}
POD=vnf-wan-site$SEDE
CLI="kubectl exec -i -n $NS $POD -- simple_switch_CLI --thrift-port 9090"
TEL=$(printf '0x0a14%02xc0' $OTRA)      # 10.20.<otra sede>.192/26
LOG=$(mktemp)

echo "== Controlador P4: sede $SEDE ($POD)"
kubectl wait --for=condition=Ready pod/$POD -n $NS --timeout=120s > /dev/null
until echo | $CLI > /dev/null 2>&1; do echo "...Esperando a BMv2..."; sleep 2; done

# el grupo de broadcast solo se crea una vez
MC=""
if ! echo mc_dump | $CLI 2>/dev/null | grep -q 'mgrp(1)'; then
    MC=$'mc_mgrp_create 1\nmc_node_create 0 2 3\nmc_node_associate 1 0'
fi

# puerto, MAC destino, IP destino => puerto de salida, prioridad (gana la más baja)
$CLI > "$LOG" 2>&1 <<REGLAS
table_clear sdwan_fwd
table_add sdwan_fwd forward 1&&&0x1ff 0&&&0 $TEL&&&0xffffffc0 => 2 1
table_add sdwan_fwd forward 1&&&0x1ff 0x000000000020&&&0xffffffffffff 0&&&0 => 2 2
table_add sdwan_fwd forward 2&&&0x1ff 0&&&0 0&&&0 => 1 2
table_add sdwan_fwd broadcast 1&&&0x1ff 0xffffffffffff&&&0xffffffffffff 0&&&0 => 1 3
table_add sdwan_fwd forward 1&&&0x1ff 0&&&0 0&&&0 => 3 4
table_add sdwan_fwd forward 3&&&0x1ff 0&&&0 0&&&0 => 1 4
$MC
REGLAS

N=$(echo "table_num_entries sdwan_fwd" | $CLI 2>/dev/null | grep -oE '[0-9]+' | tail -1)
if grep -qi error "$LOG" || [ "$N" != 6 ]; then
    echo "ERROR cargando reglas en $POD ($N entradas):"; cat "$LOG"; rm -f "$LOG"; exit 1
fi
rm -f "$LOG"
echo "   $N entradas en sdwan_fwd y grupo de broadcast listo"
