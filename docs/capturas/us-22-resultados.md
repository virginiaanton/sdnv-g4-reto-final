# US-22 · Resultados de QoS (iperf3, h1 → cpe-site1, UDP 10 Mbps, -l 1200, 10 s)

| Prueba | Recibido (Bitrate receiver) |
|---|---|
| Solo 5006 (cola 0) | 7,20 Mbps |
| Solo 5005 (cola 1) | 6,65 Mbps |
| Simultáneo: 5005 | 4,68 Mbps (mín. 2,6 garantizado) |
| Simultáneo: 5006 | 1,06 Mbps |
| Simultáneo: total | 5,74 Mbps (máx. 6,5) |

Sin QoS llegarían ~10 Mbps. Con congestión, el puerto 5005 mantiene su mínimo y se lleva casi todo el sobrante por el reparto proporcional de HTB. El exceso sobre 6,5 en la prueba 1 se debe a la cola, que sigue vaciándose después de que el emisor pare.
