# Base: la imagen de la wan de la P3.2, que ya trae OVS y Ryu (D-002)
FROM educaredes/vnf-wan

# curl para hablar con la API de Ryu; iperf3 para las pruebas de QoS
RUN apt-get update && apt-get install -y curl iperf3 && apt-get clean

# Switch de la P1.2 que usa la tabla 1, para dejar la tabla 0 a rest_qos.
# Va en la carpeta de aplicaciones de Ryu para arrancarlo como ryu.app.qos_simple_switch_13
COPY qos_simple_switch_13.py /usr/local/lib/python2.7/dist-packages/ryu/app/qos_simple_switch_13.py

# Nombres del grupo (sección 2.2 de la guía)
COPY README.txt /README.txt