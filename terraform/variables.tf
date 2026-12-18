variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "my-eks-cluster"
}

variable "key_name" {
  description = "Name of an existing EC2 key pair for SSH access to the nodes"
  type        = string
  default     = "nv-key"
}

variable "instance_types" {
  description = "Instance types for the managed node group"
  type        = list(string)
  default     = ["c7i-flex.large"]
}

variable "desired_size" {
  description = "Desired number of worker nodes"
  type        = number
  default     = 1
}

variable "min_size" {
  type    = number
  default = 1
}

variable "max_size" {
  type    = number
  default = 2
}
