# KNF wan con BMv2 (US-23): sustituye a OVS + Ryu de la P3.2
# Puertos de BMv2 (D-005): 1 = axswan (access), 2 = net1 (MPLS), 3 = cpewan (cpe)

resource "kubernetes_pod_v1" "vnf_wan" {
  for_each = local.vnf_wan_instances

  metadata {
    name      = "vnf-wan-${each.key}"
    namespace = "rdsv"
    labels = {
      "k8s-app" = "vnf-wan-${each.key}"
    }
    annotations = {
      "k8s.v1.cni.cncf.io/networks" = jsonencode([
        {
          name      = "mplswan"
          interface = "net1"
        }
      ])
    }
  }

  spec {
    container {
      name  = "vnf-wan"
      image = "virginiaanton/vnf-wan-p4"

      command = [
        "/bin/sh",
        "-c",
        <<-EOT
          set -e -x

          # túnel VXLAN 3 hacia access
          while true; do
            ACCESS_IP=$(getent hosts vnf-access-${each.key}-pod | awk '{print $1}')
            if [ -n "$ACCESS_IP" ]; then break; fi
            echo "...Esperando IP de vnf-access-${each.key}..."
            sleep 2
          done
          ip link del axswan 2>/dev/null || true
          ip link add axswan type vxlan id 3 remote $ACCESS_IP dstport 4788 dev eth0
          ip route del $ACCESS_IP via 169.254.1.1 dev eth0 2>/dev/null || true
          ip route add $ACCESS_IP via 169.254.1.1 dev eth0

          # túnel VXLAN 5 hacia cpe
          while true; do
            CPE_IP=$(getent hosts vnf-cpe-${each.key}-pod | awk '{print $1}')
            if [ -n "$CPE_IP" ]; then break; fi
            echo "...Esperando IP de vnf-cpe-${each.key}..."
            sleep 2
          done
          ip link del cpewan 2>/dev/null || true
          ip link add cpewan type vxlan id 5 remote $CPE_IP dstport 8741 dev eth0

          # las tres interfaces arriba y sin offload
          for i in axswan net1 cpewan; do
            until ip link show $i > /dev/null 2>&1; do echo "...Esperando $i..."; sleep 1; done
            ip link set $i up
            ethtool -K $i tx off rx off > /dev/null 2>&1 || true
          done

          # BMv2 (gRPC si la imagen lo trae); la tabla empieza vacía (lo rellena US-24)
          SW=simple_switch
          command -v simple_switch_grpc > /dev/null && SW=simple_switch_grpc
          exec $SW -i 1@axswan -i 2@net1 -i 3@cpewan --thrift-port 9090 \
            --log-file /tmp/bmv2 /p4/sdedge.json
        EOT
      ]

      security_context {
        privileged = true
        capabilities {
          add = ["NET_ADMIN", "SYS_ADMIN"]
        }
      }
    }
  }
}

# Servicio headless: access y cpe lo usan para encontrar la IP del pod wan
resource "kubernetes_service_v1" "vnf_wan_pod" {
  for_each = local.vnf_wan_instances

  metadata {
    name      = "vnf-wan-${each.key}-pod"
    namespace = "rdsv"
  }

  spec {
    cluster_ip = "None"
    selector   = { "k8s-app" = "vnf-wan-${each.key}" }
  }
}
