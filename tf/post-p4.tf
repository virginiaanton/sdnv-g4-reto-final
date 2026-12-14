# Política SD-WAN en las tablas P4 de las dos wan (US-24)
resource "null_resource" "post_p4" {
  depends_on = [kubernetes_pod_v1.vnf_wan]

  triggers = {
    script = filesha256("${path.module}/../p4/controller/p4-controller.sh")
    pods   = join(",", [for p in kubernetes_pod_v1.vnf_wan : p.metadata[0].uid])
  }

  provisioner "local-exec" {
    command = "bash ${path.module}/../p4/controller/p4-controller.sh 1 && bash ${path.module}/../p4/controller/p4-controller.sh 2"
  }
}
