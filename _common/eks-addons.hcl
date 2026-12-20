# -----------------------------------------------------------------------------
# eks-addons – EKS-managed add-ons for the Auto Mode cluster.
#
# Auto Mode already provides: compute autoscaling, pod/service networking,
# CoreDNS, load balancing (ALB), block storage (EBS) and the Pod Identity
# agent. This stack only installs the remaining managed add-ons:
#   - metrics-server                 (HPA cpu/memory metrics)
#   - aws-secrets-store-csi-driver-provider (Secrets Manager -> pod volumes)
#   - amazon-cloudwatch-observability (Container Insights)
#
# Add-ons are created as EKS managed add-ons (aws_eks_addon) rather than Helm
# releases so there is no in-cluster controller to maintain.
#
# Full Terragrunt fragment included by <env>/<region>/eks-addons/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
}

terraform {
  source = "${get_repo_root()}//_modules/eks-managed-addons"
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_name    = local.ctx.name
    cluster_version = read_terragrunt_config("${get_repo_root()}/_common/shared/eks.hcl").locals.kubernetes_version
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# Install managed add-ons only after the Auto Mode NodePool exists, so their
# DaemonSets/Pods have somewhere to schedule.
dependency "eks_auto_mode" {
  config_path = "../eks-auto-mode"

  mock_outputs                            = {}
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

inputs = {
  cluster_name    = dependency.eks.outputs.cluster_name
  cluster_version = dependency.eks.outputs.cluster_version

  # CloudWatch Observability uses Pod Identity for the cloudwatch-agent
  # service account (same pattern as the previous Helm-based setup).
  cloudwatch_observability = true

  secrets_store_csi_driver_provider = true
  metrics_server                    = true
}
