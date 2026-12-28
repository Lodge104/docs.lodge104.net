# -----------------------------------------------------------------------------
# eks-auto-mode – custom ARM64 NodeClass/NodePool for the EKS Auto Mode
# cluster. The built-in "general-purpose" pool is amd64-only, so a custom
# pool is required to keep the Wiki.js workload on Graviton.
#
# Full Terragrunt fragment included by <env>/<region>/eks-auto-mode/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
}

terraform {
  source = "${get_repo_root()}//_modules/auto-mode"
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_name                       = local.ctx.name
    cluster_endpoint                   = "https://example.eks.amazonaws.com"
    cluster_certificate_authority_data = base64encode(file("${get_repo_root()}/_common/mock-ca.pem"))
    node_iam_role_arn                  = "arn:aws:iam::123456789012:role/${local.ctx.name}-eks-auto"
    node_iam_role_name                 = "${local.ctx.name}-eks-auto"
    cluster_primary_security_group_id  = "sg-00000000000000001"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "vpc_endpoints" {
  config_path = "../vpc-endpoints"

  mock_outputs                            = {}
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# NodeClass/NodePool are Kubernetes custom resources, so this stack needs
# the same cluster credentials as the helm-release stack.
generate "helm_provider" {
  path      = "helm_provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-EOF
    provider "helm" {
      kubernetes = {
        host                   = "${dependency.eks.outputs.cluster_endpoint}"
        cluster_ca_certificate = base64decode("${dependency.eks.outputs.cluster_certificate_authority_data}")

        exec = {
          api_version = "client.authentication.k8s.io/v1"
          command     = "aws"
          args        = ["eks", "get-token", "--cluster-name", "${dependency.eks.outputs.cluster_name}", "--region", "${local.ctx.region}"]
        }
      }
    }
  EOF
}

inputs = {
  name                      = local.ctx.name
  cluster_name              = dependency.eks.outputs.cluster_name
  node_role_name            = dependency.eks.outputs.node_iam_role_name
  node_role_arn             = dependency.eks.outputs.node_iam_role_arn
  cluster_security_group_id = dependency.eks.outputs.cluster_primary_security_group_id

  architecture        = "arm64"
  capacity_types      = local.ctx.is_prod ? ["on-demand", "spot"] : ["spot"]
  instance_categories = ["c", "m", "r", "t"]

  # Prod keeps enough capacity for the HPA to scale; dev/test are small.
  cpu_limit        = local.ctx.is_prod ? 100 : 32
  memory_limit_gib = local.ctx.is_prod ? 400 : 128
}
