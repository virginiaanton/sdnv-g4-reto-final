#!/bin/bash

cd "$(dirname "$0")"

echo 'Deploying containerlab Internet scenario...'

sudo ovs-vsctl --may-exist add-br Internet
sudo ovs-vsctl --may-exist add-br ExtNet1
sudo ovs-vsctl --may-exist add-br ExtNet2
# topología e isp*.cfg locales
sudo mkdir -p /tmp/.clab && sudo cp sdedge-nfv-internet.yaml isp1.cfg isp2.cfg /tmp/.clab/
sudo containerlab deploy --topo /tmp/.clab/sdedge-nfv-internet.yaml

echo 'Done!'

echo ''
echo ''

# Direcciones y rutas de isp1 e isp2 por gNMI (US-10)
GNMIC="gnmic -u admin -p NokiaSrl1! --skip-verify"
ISP1=clab-sdedge-nfv-internet-isp1:57400
ISP2=clab-sdedge-nfv-internet-isp2:57400

# esperar a que gNMI responda
for R in $ISP1 $ISP2; do
    echo "Esperando a que gNMI responda en $R..."
    for i in $(seq 1 60); do
        $GNMIC -a $R capabilities > /dev/null 2>&1 && break
        sleep 2
    done
done

echo 'Configuring isp1 via gNMI...'
$GNMIC -a $ISP1 set --request-file configure_ip_address.yaml --request-vars gnmi/isp1-e1-1.yaml
$GNMIC -a $ISP1 set --request-file configure_ip_address.yaml --request-vars gnmi/isp1-e1-2.yaml
$GNMIC -a $ISP1 set --request-file configure_ip_routing.yaml --request-vars gnmi/isp1-ruta.yaml

echo 'Configuring isp2 via gNMI...'
$GNMIC -a $ISP2 set --request-file configure_ip_address.yaml --request-vars gnmi/isp2-e1-1.yaml
$GNMIC -a $ISP2 set --request-file configure_ip_address.yaml --request-vars gnmi/isp2-e1-2.yaml
$GNMIC -a $ISP2 set --request-file configure_ip_routing.yaml --request-vars gnmi/isp2-ruta.yaml

echo 'Done!'

echo ''
echo ''

echo 'Configuring client "s1" container...'

sudo docker exec -it clab-sdedge-nfv-internet-s1 ifconfig eth1 10.100.3.3 netmask 255.255.255.0
sudo docker exec -it clab-sdedge-nfv-internet-s1 ip route add 10.100.1.0/24 via 10.100.3.1 dev eth1
sudo docker exec -it clab-sdedge-nfv-internet-s1 ip route add 10.100.2.0/24 via 10.100.3.2 dev eth1
sudo docker exec -it clab-sdedge-nfv-internet-s1 ip route del default via 172.20.20.1 dev eth0
sudo docker exec -it clab-sdedge-nfv-internet-s1 ip route add default via 10.100.3.1 dev eth1
echo 'Done!'

echo ''
echo ''

echo 'Configuring NAT for isp1 router...'

sudo ip addr add 10.0.0.2/30 dev isp1_e1-1
sudo ip link set dev isp1_e1-1 up
sudo ip route add 10.100.1.0/24 via 10.0.0.1 dev isp1_e1-1
sudo ip route add 10.100.3.0/24 via 10.0.0.1 dev isp1_e1-1
sudo vnx_config_nat isp1_e1-1 $(ip route | grep default | cut -d" " -f 5)

echo 'Done!'

echo ''
echo ''

echo 'Configuring NAT for isp2 router...'

sudo ip addr add 10.0.0.6/30 dev isp2_e1-1
sudo ip link set dev isp2_e1-1 up
sudo ip route add 10.100.2.0/24 via 10.0.0.5 dev isp2_e1-1
sudo vnx_config_nat isp2_e1-1 $(ip route | grep default | cut -d" " -f 5)

echo 'Done!'

echo ''
echo ''

echo 'Opening consoles...'

./sdw-clab-consoles.sh open

echo 'Done!'

echo ''
echo ''

echo 'All done!'
