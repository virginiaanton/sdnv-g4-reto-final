# US-22 · Resultados de QoS (iperf3, h1 → cpe-site1, UDP 10 Mbps, -l 1200, 10 s)

| Prueba | Recibido |
|---|---|
| Solo 5006 (cola 0) | ≈ 6,9 Mbps |
| Solo 5005 (cola 1) | ≈ 6,3 Mbps |
| Simultáneo: 5005 | ≈ 4,5 Mbps (mín. 2,6 garantizado) |
| Simultáneo: 5006 | ≈ 1,0 Mbps |
| Simultáneo: total | ≈ 5,5 Mbps (máx. 6,5) |

Recibido = Transfer del receptor × 8 / 10 s. El techo global limita a ~6,5 Mbps; con congestión, el puerto 5005 mantiene su mínimo y se lleva casi todo el sobrante por el reparto proporcional de HTB.
