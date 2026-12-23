terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3"
    }
  }
}

# Custom NodeClass + NodePool, packaged as a local chart so Terraform can
# install them without requiring the EKS Auto Mode CRDs to exist at plan time
# (kubernetes_manifest would fail the first `terragrunt run --all plan` on a
# fresh account).
resource "helm_release" "nodes" {
  name      = "eks-auto-mode-nodes"
  chart     = "${path.module}/chart"
  namespace = "kube-system"
  atomic    = true
  wait      = true

  values = [
    yamlencode({
      name                   = var.name
      nodeRoleName           = var.node_role_name
      clusterSecurityGroupId = var.cluster_security_group_id
      clusterTagKey          = "kubernetes.io/cluster/${var.cluster_name}"
      clusterTagValue        = "shared"
      architecture           = var.architecture
      capacityTypes          = var.capacity_types
      instanceCategories     = var.instance_categories
      minInstanceGeneration  = var.min_instance_generation
      cpuLimit               = var.cpu_limit
      memoryLimitGib         = var.memory_limit_gib
    })
  ]
}

# Custom NodeClasses need an access entry so their nodes can join the cluster.
resource "aws_eks_access_entry" "node" {
  cluster_name  = var.cluster_name
  principal_arn = var.node_role_arn
  type          = "EC2"

  tags = var.tags
}

resource "aws_eks_access_policy_association" "node" {
  cluster_name  = var.cluster_name
  principal_arn = var.node_role_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSAutoNodePolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.node]
}
