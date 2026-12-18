output "update_kubeconfig" {
  value = "aws eks update-kubeconfig --name ${var.cluster_name} --region ${var.region}"
}
