# -----------------------------------------------------------------------------
# eks – EKS Auto Mode cluster.
# Module: terraform-aws-modules/eks/aws ~> 21.x (requires AWS provider >= 6.0).
#
# EKS Auto Mode manages the control-plane-adjacent capabilities (compute
# autoscaling, pod/service networking, load balancing, DNS and block
# storage) as core components. There are no managed node groups, no
# Cluster Autoscaler, no AWS Load Balancer Controller Helm chart, and no
# vpc-cni/kube-proxy/coredns addons to install.
#
# Nodes run in private subnets with no NAT; all AWS API traffic (image pulls,
# EKS Auth/STS, Secrets Manager, logs, controllers) goes through the VPC
# endpoints in _common/vpc-endpoints.hcl. The cluster is IPv6 so pods can
# reach IPv6-enabled internet hosts (e.g. an OIDC provider) through the VPC's
# egress-only internet gateway; pod-to-IPv4 traffic (VPC endpoints, Aurora) is
# translated to the node's IPv4 address by the VPC CNI.
#
# kubernetes_version lives in _common/shared/eks.hcl.
#
# Full Terragrunt fragment included by <env>/<region>/eks/terragrunt.hcl. Env
# shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx    = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
  shared = read_terragrunt_config("${get_repo_root()}/_common/shared/eks.hcl").locals
}

terraform {
  source = "tfr:///terraform-aws-modules/eks/aws?version=21.24.0"
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    vpc_id          = "vpc-00000000000000000"
    private_subnets = ["subnet-00000000000000001", "subnet-00000000000000002", "subnet-00000000000000003"]
    intra_subnets   = ["subnet-00000000000000004", "subnet-00000000000000005", "subnet-00000000000000006"]
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

inputs = {
  name               = local.ctx.name
  kubernetes_version = local.shared.kubernetes_version

  # Immutable: changing this forces a new cluster.
  ip_family = "ipv6"

  endpoint_public_access  = true
  endpoint_private_access = true

  enable_cluster_creator_admin_permissions = true

  # Auto Mode: AWS manages the compute, networking, load-balancing and
  # storage capabilities. Built-in node pools are omitted; a custom arm64
  # NodePool is created by _common/eks-auto-mode.hcl so the cluster keeps
  # using Graviton instances. node_pools must be null (not []) when using
  # custom-only node pools - the module otherwise attaches node_role_arn and
  # EKS rejects the cluster.
  create_auto_mode_iam_resources = true
  compute_config = {
    enabled = true
  }

  # IRSA stays available for anything that prefers it; Pod Identity is the
  # primary mechanism for workload IAM (built into Auto Mode nodes).
  enable_irsa = true

  vpc_id = dependency.vpc.outputs.vpc_id
  # Nodes and control-plane ENIs use private subnets. Auto Mode supports
  # private subnets directly; no public IP or NAT is required because image
  # pulls and AWS APIs go through VPC endpoints.
  subnet_ids               = dependency.vpc.outputs.private_subnets
  control_plane_subnet_ids = dependency.vpc.outputs.intra_subnets
}
