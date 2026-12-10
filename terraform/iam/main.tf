provider "aws" {
  region = "us-east-1"
}


locals {
  custome_tags = {
        Environment = "dev"
        ManagedBy   = "terraform"
  }
}


resource "aws_iam_role" "eks_node" {
  name = "ec2_worker"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
  tags = local.custome_tags
}

resource "aws_iam_role_policy_attachment" "worker_node_policy" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "cni_policy" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

resource "aws_iam_role_policy_attachment" "ecr_read_only" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "eks_node" {
  name = "eks-self-managed-node-profile"
  role = aws_iam_role.eks_node.name
}

# data "aws_iam_role" "iam_data" {
#   name = "ec2_worker"
# }
resource "aws_eks_access_entry" "nodes" {
  cluster_name  = "demo-eks"
  principal_arn = aws_iam_role.eks_node.arn
  type          = "EC2_LINUX"
}
