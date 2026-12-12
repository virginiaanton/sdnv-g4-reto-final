#!/bin/bash
# Compila p4/sdedge.p4 y construye la imagen de la KNF wan (US-16).
#
# Uso, desde cualquier carpeta:
#   img/vnf-wan-p4/build.sh <cuenta-de-docker-hub>
#
# No sube la imagen: al final dice el comando para hacerlo.

set -e
CUENTA=${1:?"Uso: $0 <cuenta-de-docker-hub>"}

# Ir a la raíz del repositorio (dos carpetas por encima de este script)
cd "$(dirname "$0")/../.."

echo "== 1. Compilar p4/sdedge.p4"
docker run --rm -v "$PWD/p4:/p4" p4lang/p4c \
    p4c --target bmv2 --arch v1model -o /p4/build /p4/sdedge.p4

echo "== 2. Copiar el programa compilado a la carpeta de la imagen"
cp p4/build/sdedge.json img/vnf-wan-p4/sdedge.json

echo "== 3. Construir la imagen $CUENTA/vnf-wan-p4"
docker build -t "$CUENTA/vnf-wan-p4" img/vnf-wan-p4

echo "Imagen lista. Para subirla: docker push $CUENTA/vnf-wan-p4"
