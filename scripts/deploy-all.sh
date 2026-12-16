#!/bin/bash
# Arranca el escenario completo del reto desde cero (US-30).
#
# Uso, desde cualquier carpeta:
#   scripts/deploy-all.sh
#
# Orden: comprobaciones -> sedes (VNX) -> Internet (Containerlab + gNMI)
#        -> telemetría (Docker Compose) -> KNF (Terraform, que al final
#        aplica la QoS de G4 y carga las tablas P4) -> resumen.
# Requisito: la VM se preparó una vez con bin/prepare-k8slab.
# Si algo ya estaba arrancado, primero hay que lanzar scripts/destroy-all.sh.

set -e
REPO="$(cd "$(dirname "$0")/.." && pwd)"
TELEMETRIA=/home/upm/telemetria
export SDWNS=${SDWNS:-rdsv}
INICIO=$(date +%s)

paso()  { echo; echo "==== $*"; }
falla() { echo; echo "ERROR: $*" >&2; exit 1; }

paso "0/5 Comprobaciones previas"
# microk8s rehace sus certificados, reinicia Kubernetes y mata los pods cada vez
# que cambian las IPs de la VM, y clab las cambia en cada arranque (D-013)
sudo touch /var/snap/microk8s/current/var/lock/no-cert-reissue
# con un solo nodo no hace falta elegir líder, y perder el liderazgo cuando la
# VM va lenta cierra kubelite entero varios minutos (D-013). Solo la primera vez.
REINICIAR=""
for a in kube-controller-manager kube-scheduler; do
    f=/var/snap/microk8s/current/args/$a
    if ! sudo grep -qx -- '--leader-elect=false' "$f"; then
        sudo sed -i '$a --leader-elect=false' "$f"
        REINICIAR=1
    fi
done
# microk8s pudo quedar parado (sudo microk8s stop): se arranca y se espera
sudo microk8s start > /dev/null
if [ -n "$REINICIAR" ]; then
    echo "Desactivada la elección de líder de microk8s: se reinicia kubelite"
    sudo snap restart microk8s.daemon-kubelite > /dev/null
fi
sudo microk8s status --wait-ready --timeout 180 > /dev/null || falla "microk8s no arranca"
kubectl get nodes | grep -q ' Ready' || falla "el nodo de Kubernetes no está Ready"
for br in AccessNet1 AccessNet2 ExtNet1 ExtNet2 MplsWan; do
    sudo ovs-vsctl br-exists $br || falla "falta el switch $br: ¿se lanzó bin/prepare-k8slab?"
done
for nad in accessnet1 accessnet2 extnet1 extnet2 mplswan; do
    kubectl get -n $SDWNS network-attachment-definitions $nad > /dev/null 2>&1 \
        || falla "falta la red de Multus $nad: ¿se lanzó bin/prepare-k8slab?"
done
command -v jq > /dev/null || falla "falta jq (lo usa qos/configurar-qos.sh): sudo apt install -y jq"
# no se arranca encima de un despliegue anterior
if kubectl get pods -n $SDWNS 2>/dev/null | grep -q vnf- \
   || docker ps --format '{{.Names}}' | grep -qE '^(clab-sdedge|gnmic$|kafka$|prometheus$)'; then
    falla "quedan restos de un arranque anterior: lanza primero scripts/destroy-all.sh"
fi
echo "Todo listo para arrancar"

paso "1/5 Sedes remotas y voip-gw (VNX)"
sudo vnx -f "$REPO/vnx/sdedge_nfv_sedes.xml" -t

paso "2/5 Internet (Containerlab) y configuración de isp1 e isp2 por gNMI"
# el script de clab termina abriendo consolas: si eso falla no importa,
# por eso se comprueba después que la configuración gNMI ha entrado
"$REPO/clab/sdw-clab-deploy.sh" || true
for X in 1 2; do
    gnmic -u admin -p NokiaSrl1! --skip-verify -e json_ietf -a clab-sdedge-nfv-internet-isp$X:57400 \
        get --path "/interface[name=ethernet-1/1]/subinterface[index=0]/ipv4/address" 2>/dev/null \
        | grep -q "10.100.$X.254/24" || falla "isp$X no tiene su dirección: ha fallado la configuración gNMI"
done
echo "isp1 e isp2 configurados"

paso "3/5 Telemetría (gNMIc, Kafka, Prometheus y Grafana), fuera de ~/shared por la Nota 8"
rm -rf "$TELEMETRIA" && cp -r "$REPO/docker" "$TELEMETRIA"
chmod +rx "$TELEMETRIA/prometheus" "$TELEMETRIA/prometheus/prometheus.yaml"
# Grafana (US-32) lee sus ficheros como otro usuario: tienen que ser legibles por todos
[ -d "$TELEMETRIA/grafana" ] && chmod -R a+rX "$TELEMETRIA/grafana"
(cd "$TELEMETRIA" && docker compose up -d)
echo "Esperando a que Kafka esté listo..."
ESTADO=""
until [ "$ESTADO" = "healthy" ]; do
    sleep 3
    ESTADO=$(docker inspect -f '{{.State.Health.Status}}' kafka 2>/dev/null || true)
done
# gNMIc se reinicia para que la sincronización inicial on-change llegue a Kafka
docker restart gnmic > /dev/null
echo "Kafka listo y gNMIc reiniciado"
# el primer arranque de Grafana (su base de datos) gasta mucha CPU: se espera a
# que acabe antes de crear los pods, para que no coincidan (D-013)
echo "Esperando a que Grafana esté listo..."
for i in $(seq 60); do
    curl -sf localhost:3000/api/health > /dev/null && break
    [ $i -eq 60 ] && falla "Grafana no responde en localhost:3000: mira docker logs grafana"
    sleep 3
done
echo "Grafana listo"

paso "4/5 KNF access, cpe y wan con Terraform (incluye QoS de G4 y tablas P4)"
# Kubernetes tiene que responder antes de crear los pods (D-013)
sudo microk8s status --wait-ready --timeout 180 > /dev/null || falla "microk8s no responde antes de Terraform"
cd "$REPO/tf"
terraform init -input=false > /dev/null
terraform apply -auto-approve --var-file=dev2.tfvars
kubectl wait --for=condition=Ready pod --all -n $SDWNS --timeout=180s > /dev/null \
    || falla "los pods de las KNF no llegan a Ready: mira kubectl get pods -n $SDWNS"

paso "5/5 Resumen"
kubectl get pods -n $SDWNS -o wide
cat <<FIN

Prometheus:          http://localhost:9090
Grafana:             http://localhost:3000 (admin / admin; el panel se ve sin iniciar sesión)
API de Ryu (access): http://localhost:31890 (sede 1)  http://localhost:31891 (sede 2)
API de Ryu (cpe):    http://localhost:31892 (sede 1)  http://localhost:31893 (sede 2)
Tiempo total:        $(( ($(date +%s) - INICIO) / 60 )) min

Siguiente paso: scripts/verify.sh
FIN