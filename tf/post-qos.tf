# QoS de G4 (US-21)
resource "null_resource" "post_qos" {
  depends_on = [
    kubernetes_pod_v1.vnf_access,
    kubernetes_service_v1.vnf_access_ryu,
  ]

  triggers = {
    script = filesha256("${path.module}/../qos/configurar-qos.sh")
  }

  provisioner "local-exec" {
    command = "bash ${path.module}/../qos/configurar-qos.sh"
  }
}
