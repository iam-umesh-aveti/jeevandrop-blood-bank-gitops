# JeevanDrop - EKS infrastructure (Terraform)

Creates the AWS network, EKS cluster, one managed node group and the EBS CSI driver.

    terraform init
    terraform plan
    terraform apply
    # then run the command shown in the "update_kubeconfig" output

Practice setup: the security group is open to the internet and nodes use public subnets.
Restrict both before any real use. Do not commit state files, .tfvars files or key (.pem) files.
