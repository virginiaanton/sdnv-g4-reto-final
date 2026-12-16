#!/bin/bash
# Para el escenario completo del reto, en orden inverso al arranque (US-30).
#
# Uso, desde cualquier carpeta:
#   scripts/destroy-all.sh
#
# No se para al primer error: si una parte ya estaba parada, sigue con las demás.
# No toca lo que crea bin/prepare-k8slab (namespace, Multus, switches OVS).

REPO="$(cd "$(dirname "$0")/.." && pwd)"
TELEMETRIA=/home/upm/telemetria
export SDWNS=${SDWNS:-rdsv}

paso() { echo; echo "==== $*"; }

paso "1/4 KNF (Terraform)"
# para borrar los pods, Kubernetes tiene que estar en marcha
sudo microk8s start > /dev/null
sudo microk8s status --wait-ready --timeout 180 > /dev/null
cd "$REPO/tf"
terraform init -input=false > /dev/null
terraform destroy -auto-approve --var-file=dev2.tfvars
kubectl wait --for=delete pod --all -n $SDWNS --timeout=120s 2>/dev/null

paso "2/4 Telemetría"
if [ -d "$TELEMETRIA" ]; then
    (cd "$TELEMETRIA" && docker compose down)
else
    echo "No hay $TELEMETRIA: nada que parar"
fi

paso "3/4 Internet (Containerlab)"
# sdw-clab-destroy.sh usa rutas relativas: se lanza desde clab/
(cd "$REPO/clab" && ./sdw-clab-destroy.sh)
# por si quedó algún contenedor del laboratorio
if docker ps -a --format '{{.Names}}' | grep -q '^clab-sdedge'; then
    sudo containerlab destroy --all --cleanup
fi

paso "4/4 Sedes remotas y voip-gw (VNX)"
sudo vnx -f "$REPO/vnx/sdedge_nfv_sedes.xml" --destroy

paso "Comprobación: tiene que estar todo vacío"
echo "-- Pods en $SDWNS:";      kubectl get pods -n $SDWNS 2>&1
echo "-- Contenedores Docker:"; docker ps --format '{{.Names}}'
echo "-- Contenedores VNX:";    sudo lxc-ls --running