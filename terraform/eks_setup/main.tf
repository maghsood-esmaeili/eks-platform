provider "aws" {
  region = "us-east-1"
}

locals {
  custome_tags = {
        Environment = "dev"
        ManagedBy   = "terraform"
  }
}

resource "aws_iam_role" "eks_cluster_role" {
  name = "eksClusterRole"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "eks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
  tags = local.custome_tags
}
resource "aws_iam_role_policy_attachment" "eks_cluster_policy" {
  role       = aws_iam_role.eks_cluster_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}


resource "aws_eks_cluster" "demo-eks" {
    name = "demo-eks"
    vpc_config {
      subnet_ids = data.aws_subnets.default.ids
      # endpoint_private_access = var.endpoint_private_access
      # endpoint_public_access  = var.endpoint_public_access
      # public_access_cidrs     = var.public_access_cidrs
    }
    version = "1.37"
    access_config {
      authentication_mode                         = "API_AND_CONFIG_MAP"
      bootstrap_cluster_creator_admin_permissions = true
    }
    compute_config {
      enabled = false
    }
    kubernetes_network_config {
    elastic_load_balancing {
      enabled = false
    }
  }
  storage_config {
    block_storage {
      enabled = false
    }
  }
  tags = local.custome_tags
  
  

    role_arn = aws_iam_role.eks_cluster_role.arn
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
        name   = "vpc-id"
        values = [data.aws_vpc.default.id]
  }
  filter {
    name = "availability-zone"
    values = [ "us-east-1a", "us-east-1b", "us-east-1c", "us-east-1d", "us-east-1f" ]
  }
}