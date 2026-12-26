terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}
provider "aws" { region = var.region }
data "aws_availability_zones" "az" { state = "available" }

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"
  name    = var.name
  cidr    = "10.0.0.0/16"
  azs     = slice(data.aws_availability_zones.az.names, 0, 2)
  public_subnets          = ["10.0.1.0/24", "10.0.2.0/24"]
  map_public_ip_on_launch = true   # lab choice: no NAT cost, Ansible can SSH
  public_subnet_tags      = { "kubernetes.io/role/elb" = 1 }
}

module "eks" {
  source          = "terraform-aws-modules/eks/aws"
  version         = "~> 20.0"
  cluster_name    = var.name
  cluster_version = var.k8s_version
  vpc_id          = module.vpc.vpc_id
  subnet_ids      = module.vpc.public_subnets
  cluster_endpoint_public_access           = true
  enable_cluster_creator_admin_permissions = true

  cluster_addons = {
    coredns            = {}
    kube-proxy         = {}
    vpc-cni            = { before_compute = true }
    aws-ebs-csi-driver = {}
  }

  node_security_group_additional_rules = {
    ssh = {
      type = "ingress", protocol = "tcp", from_port = 22, to_port = 22
      cidr_blocks = [var.my_ip_cidr], description = "SSH for Ansible"
    }
    self_all = {
      type = "ingress", protocol = "-1", from_port = 0, to_port = 0
      self = true, description = "node to node (includes 9100)"
    }
  }

  eks_managed_node_groups = {
    workers = {
      instance_types = [var.instance_type]
      min_size       = 2
      desired_size   = 3
      max_size       = 4
      key_name       = var.key_name
      iam_role_additional_policies = {
        ebs = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
      }
      metadata_options = { http_tokens = "required", http_put_response_hop_limit = 2 }
      tags = { AnsibleRole = "eks-worker" }
    }
  }
}
output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}
