# Base: nuestra imagen de access (OVS + Ryu + QoS)
FROM virginiaanton/vnf-access-of

# iptables para el NAT de la cpe
RUN apt-get update && apt-get install -y iptables && apt-get clean

# vnf-cpe.tf lo ejecuta como /vnx_config_nat, así que va en la raíz
COPY vnx_config_nat /vnx_config_nat
RUN chmod +x /vnx_config_nat

# Nombres del grupo
COPY README.txt /README.txt