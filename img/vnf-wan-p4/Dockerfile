# Imagen de la KNF wan del reto (US-16): BMv2 con el programa sdedge.p4 compilado.
# Se construye con build.sh, que antes compila el programa y copia aquí sdedge.json.

# Base: imagen oficial de BMv2 (trae simple_switch y simple_switch_CLI)
FROM p4lang/behavioral-model

# Herramientas de red que usará el script del pod (crear los túneles VXLAN,
# rutas, capturas) y ethtool para desactivar el offload de las interfaces
RUN apt-get update && apt-get install -y --no-install-recommends \
        iproute2 iputils-ping tcpdump ethtool net-tools \
    && rm -rf /var/lib/apt/lists/*

# Programa P4 compilado
COPY sdedge.json /p4/sdedge.json

# Nombres del grupo (sección 2.2 de la guía)
COPY README.txt /README.txt
