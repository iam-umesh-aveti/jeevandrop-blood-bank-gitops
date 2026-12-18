# Security Group
# NOTE: this allows all inbound traffic from anywhere. Fine for practice only.
# For real use, restrict ingress (allow the group itself, and SSH from your IP only).
resource "aws_security_group" "eks_sg" {
  name        = "eks-security-group"
  description = "EKS security group"
  vpc_id      = aws_vpc.myvpc.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "eks-security-group"
  }
}
