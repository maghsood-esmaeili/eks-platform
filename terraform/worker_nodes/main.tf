provider "aws" {
    region = "us-east-1"
  
}
locals {
  node_user_data = <<-EOT
    MIME-Version: 1.0
    Content-Type: multipart/mixed; boundary="BOUNDARY"

    --BOUNDARY
    Content-Type: application/node.eks.aws

    ---
    apiVersion: node.eks.aws/v1alpha1
    kind: NodeConfig
    spec:
      cluster:
        name: ${data.aws_eks_cluster.demo.name}
        apiServerEndpoint: ${data.aws_eks_cluster.demo.endpoint}
        certificateAuthority: ${data.aws_eks_cluster.demo.certificate_authority[0].data}
        cidr: ${data.aws_eks_cluster.demo.kubernetes_network_config[0].service_ipv4_cidr}

    --BOUNDARY--
  EOT
}

data "aws_ssm_parameter" "eks_ami" {
  name = "/aws/service/eks/optimized-ami/${data.aws_eks_cluster.demo.version}/amazon-linux-2023/x86_64/standard/recommended/image_id"
}

resource "aws_launch_template" "nodes" {
  name_prefix   = "demo-self-managed-"
  image_id      = data.aws_ssm_parameter.eks_ami.value
  instance_type = "t3.medium"

  iam_instance_profile {
    name = "eks-self-managed-node-profile"
  }

  vpc_security_group_ids = [
    data.aws_eks_cluster.demo.vpc_config[0].cluster_security_group_id
  ]

  user_data = base64encode(local.node_user_data)

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size = 20
      volume_type = "gp3"
      encrypted   = true
    }
  }

#   metadata_options {
#     http_endpoint               = "enabled"
#     http_tokens                 = "required"
#     http_put_response_hop_limit = 2   # 2 so pods using IMDS (e.g. the CNI) still work
#   }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "demo-self-managed-node"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}


data "aws_eks_cluster" "demo" {
  name = "eks-demo"   # exact name from the console
}

resource "aws_autoscaling_group" "nodes" {
  name                = "demo-self-managed-nodes"
  min_size            = 1
  max_size            = 4
  desired_capacity    = 2
  vpc_zone_identifier = ["subnet-0107e8d53a31c1fed", "subnet-0e358e8fba6c25bca"]  # private subnets

  launch_template {
    id      = aws_launch_template.nodes.id
    version = aws_launch_template.nodes.latest_version
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  # Required so EKS and the cloud controller recognise these instances
  tag {
    key                 = "kubernetes.io/cluster/${data.aws_eks_cluster.demo.name}"
    value               = "owned"
    propagate_at_launch = true
  }

  # Needed if you use Cluster Autoscaler
  tag {
    key                 = "k8s.io/cluster-autoscaler/enabled"
    value               = "true"
    propagate_at_launch = true
  }

  lifecycle {
    ignore_changes = [desired_capacity]
  }
}