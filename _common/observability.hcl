# -----------------------------------------------------------------------------
# observability – standalone CloudWatch Agent OTLP collector for CloudWatch
# Omni. This intentionally does NOT use the amazon-cloudwatch-observability
# EKS managed add-on: that add-on enables Application Signals, which is a
# different CloudWatch product. The agent here only receives OTLP from the
# wiki and exports it to CloudWatch's per-signal OTLP endpoints, which the
# Omni Dataset integration reads.
#
# Full Terragrunt fragment included by <env>/<region>/observability/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx    = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
  shared = read_terragrunt_config("${get_repo_root()}/_common/shared/docs.hcl").locals
}

terraform {
  source = "${get_repo_root()}//_modules/observability"
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_name                       = local.ctx.name
    cluster_endpoint                   = "https://example.eks.amazonaws.com"
    cluster_certificate_authority_data = base64encode(file("${get_repo_root()}/_common/mock-ca.pem"))
    oidc_provider_arn                  = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.${local.ctx.region}.amazonaws.com/id/00000000000000000000000000000000"
    oidc_provider                      = "oidc.eks.${local.ctx.region}.amazonaws.com/id/00000000000000000000000000000000"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "ecr" {
  config_path = "${get_repo_root()}/global/ecr"

  mock_outputs = {
    repository_urls = {
      (local.shared.adot_image_repository)                = "123456789012.dkr.ecr.${local.ctx.region}.amazonaws.com/${local.shared.adot_image_repository}"
      (local.shared.cloudwatch_agent_image_repository)    = "123456789012.dkr.ecr.${local.ctx.region}.amazonaws.com/${local.shared.cloudwatch_agent_image_repository}"
      (local.shared.cloudwatch_agent_operator_repository) = "123456789012.dkr.ecr.${local.ctx.region}.amazonaws.com/${local.shared.cloudwatch_agent_operator_repository}"
    }
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "eks_auto_mode" {
  config_path = "../eks-auto-mode"

  mock_outputs                            = {}
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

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

    provider "kubernetes" {
      host                   = "${dependency.eks.outputs.cluster_endpoint}"
      cluster_ca_certificate = base64decode("${dependency.eks.outputs.cluster_certificate_authority_data}")

      exec {
        api_version = "client.authentication.k8s.io/v1"
        command     = "aws"
        args        = ["eks", "get-token", "--cluster-name", "${dependency.eks.outputs.cluster_name}", "--region", "${local.ctx.region}"]
      }
    }
  EOF
}

inputs = {
  name              = local.ctx.name
  cluster_name      = dependency.eks.outputs.cluster_name
  oidc_provider_arn = dependency.eks.outputs.oidc_provider_arn
  oidc_provider     = dependency.eks.outputs.oidc_provider

  agent_repository    = dependency.ecr.outputs.repository_urls[local.shared.cloudwatch_agent_image_repository]
  agent_tag           = local.shared.cloudwatch_agent_image_tag
  operator_repository = dependency.ecr.outputs.repository_urls[local.shared.cloudwatch_agent_operator_repository]
  operator_tag        = local.shared.cloudwatch_agent_operator_tag

  chart_version = "6.6.0"
  region        = local.ctx.region
}