# EKS Cluster
resource "aws_eks_cluster" "mycluster" {
  name     = var.cluster_name
  role_arn = aws_iam_role.cluster_role.arn

  vpc_config {
    subnet_ids = [
      aws_subnet.subnet1.id,
      aws_subnet.subnet2.id
    ]
  }

  depends_on = [
    aws_iam_role_policy_attachment.cluster_policy
  ]
}

# Launch Template
resource "aws_launch_template" "eks_launch_template" {
  name = "eks-launch-template"

  key_name = var.key_name

  vpc_security_group_ids = [
    aws_security_group.eks_sg.id,
    aws_eks_cluster.mycluster.vpc_config[0].cluster_security_group_id
  ]
}

# One Managed Node Group
resource "aws_eks_node_group" "mynodegroup" {
  cluster_name    = aws_eks_cluster.mycluster.name
  node_group_name = "my-eks-node-group"
  node_role_arn   = aws_iam_role.node_role.arn
  subnet_ids = [
    aws_subnet.subnet1.id,
    aws_subnet.subnet2.id
  ]

  instance_types = var.instance_types
  ami_type       = "AL2023_x86_64_STANDARD"

  launch_template {
    id      = aws_launch_template.eks_launch_template.id
    version = "$Latest"
  }

  scaling_config {
    desired_size = var.desired_size
    min_size     = var.min_size
    max_size     = var.max_size
  }

  depends_on = [
    aws_iam_role_policy_attachment.worker_policy,
    aws_iam_role_policy_attachment.cni_policy,
    aws_iam_role_policy_attachment.ecr_policy
  ]
}
