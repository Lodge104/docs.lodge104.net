# -----------------------------------------------------------------------------
# docs – Wiki.js (requarks/wiki 3.x) Helm release on EKS, behind the ALB
# ingress and CloudFront.
# Chart version and release name/namespace: _common/shared/docs.hcl.
#
# Helm values are composed from files in _common/docs/ (applied in order;
# later blocks override earlier ones, maps are merged):
#   base.yaml               shared chart values (all envs)
#   env-values.yaml.tpl     per-env sizing/hosts/DB/resources/probes
#   ingress.yaml.tpl        ALB ingress annotations + host
#
# Env-level knobs (<env>/env.hcl, `docs = { ... }` map unless noted):
#   replica_count, resources_preset, pdb_create, pdb_min_available (required)
#   admin_email              default "support@<domain>"
#   hpa_enabled              default true
#   hpa_max_replicas         default 6 in prod, 2 otherwise
#   resource_limits          explicit requests/limits (default true)
#   (the data volume is a per-replica cache; no persistent volume is used)
#   helm_timeout             helm_release timeout seconds (default 900;
#                            null -> module default)
#   admin_secret_recovery_window_in_days  default 7 (null -> module default)
#   serves_root_domain (top-level) -> canonical hostname docs.<domain>
#
# Full Terragrunt fragment included by <env>/<region>/docs/terragrunt.hcl.
# Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
  rds = read_terragrunt_config("${get_repo_root()}/_common/shared/rds.hcl").locals
  doc = local.ctx.env_vars.docs

  # Chart / release identifiers.
  release       = read_terragrunt_config("${get_repo_root()}/_common/shared/docs.hcl").locals
  chart         = local.release.chart
  repository    = local.release.repository
  chart_version = local.release.chart_version
  chart_path    = "${get_repo_root()}/_common/docs/chart"
  release_name  = local.release.release_name
  namespace     = local.release.namespace
  image_tag     = local.release.image_tag
  image_repo    = local.release.image_repository

  # Wiki.js has no Bitnami-style resourcesPreset; map the env knob to
  # concrete requests/limits used in env-values.yaml.tpl.
  resource_presets = {
    small = {
      requests = { cpu = "50m", memory = "128Mi" }
      limits   = { cpu = "500m", memory = "512Mi" }
    }
    medium = {
      requests = { cpu = "100m", memory = "256Mi" }
      limits   = { cpu = "1000m", memory = "1Gi" }
    }
    large = {
      requests = { cpu = "250m", memory = "512Mi" }
      limits   = { cpu = "1500m", memory = "2Gi" }
    }
  }

  # The RDS secret is mounted via the AWS Secrets Store CSI Driver. The
  # SecretProviderClass (created by _modules/helm-release) writes the
  # password to a file under /mnt/secrets-store/rds, which the chart reads
  # via DB_PASS_FILE.
  rds_secret_name = "${local.ctx.name}-rds-credentials"

  # Feature flags (see header). Defaults match test/prod; dev opts out.
  flags = {
    hpa_enabled         = try(local.doc.hpa_enabled, true)
    hpa_max_replicas    = try(local.doc.hpa_max_replicas, local.ctx.is_prod ? 6 : 2)
    resource_limits     = try(local.doc.resource_limits, true)
    helm_timeout        = try(local.doc.helm_timeout, 900)
    admin_recovery_days = try(local.doc.admin_secret_recovery_window_in_days, 7)
    admin_email         = try(local.doc.admin_email, "support@${local.ctx.domain}")
  }

  # Prod's canonical site is docs.<domain>; other envs use
  # <env>.docs.<domain>.
  wiki_host = local.ctx.docs_domain
}

terraform {
  source = "${get_repo_root()}//_modules/helm-release"
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_name                       = local.ctx.name
    cluster_endpoint                   = "https://example.eks.amazonaws.com"
    cluster_certificate_authority_data = base64encode(file("${get_repo_root()}/_common/mock-ca.pem"))
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "rds" {
  config_path = "../rds"

  mock_outputs = {
    cluster_endpoint = "${local.ctx.name}.cluster-xxxxxxxxxxxx.${local.ctx.region}.rds.amazonaws.com"
    cluster_master_user_secret = [
      { secret_arn = "arn:aws:secretsmanager:${local.ctx.region}:000000000000:secret:mock-xxxxxx" }
    ]
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "acm" {
  config_path = "../acm"

  mock_outputs = {
    acm_certificate_arn = "arn:aws:acm:${local.ctx.region}:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "alb_security_group" {
  config_path = "../alb-security-group"

  mock_outputs = {
    cloudfront_prefix_list_id = "pl-00000000"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# No outputs needed; enforces apply ordering so the managed add-ons exist
# before the Wiki.js Ingress and pods.
dependency "observability" {
  config_path = "../observability"

  mock_outputs = {
    collector_endpoint = "http://cloudwatch-agent.amazon-cloudwatch.svc.cluster.local:4318"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "ecr" {
  config_path = "${get_repo_root()}/global/ecr"

  mock_outputs = {
    repository_urls = {
      (local.image_repo)                    = "123456789012.dkr.ecr.${local.ctx.region}.amazonaws.com/${local.image_repo}"
      (local.release.adot_image_repository) = "123456789012.dkr.ecr.${local.ctx.region}.amazonaws.com/${local.release.adot_image_repository}"
    }
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# No outputs needed; enforces apply ordering so the Auto Mode NodePool exists
# before the Wiki.js pods are scheduled.
dependency "eks_auto_mode" {
  config_path = "../eks-auto-mode"

  mock_outputs                            = {}
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# Ordering-only dependency (no outputs): keep eks-addons (and the Secrets
# Store CSI Driver's SecretProviderClass CRD) alive until after the
# wiki-infra Helm release is uninstalled during `run --all destroy`.
# Otherwise Helm cannot build its delete plan for the SecretProviderClass
# once the CRD is gone, and the release is left stuck "uninstalling". A
# `dependencies` block is used instead of `dependency` because there are no
# outputs to read (and the add-ons state is legitimately empty after destroy).
dependencies {
  paths = ["../eks-addons"]
}

generate "helm_provider" {
  path      = "helm_provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-EOF
    # helm provider v3 (_modules/helm-release requires ~> 3.3): `kubernetes`
    # and `exec` are object attributes, not nested blocks.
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

inputs = merge(
  {
    release_name  = local.release_name
    repository    = local.repository
    chart         = local.chart
    chart_path    = local.chart_path
    chart_version = local.chart_version
    namespace     = local.namespace
    atomic        = true

    rds_master_user_secret_arn = dependency.rds.outputs.cluster_master_user_secret[0].secret_arn
    rds_secret_name            = local.rds_secret_name
    rds_secret_key             = "password"
    rds_ca_bundle_path         = "${get_repo_root()}/_common/docs/rds-global-bundle.pem"
    rds_ca_secret_name         = "wiki-rds-ca"

    # The RDS secret is mounted via the AWS Secrets Store CSI Driver (Pod
    # Identity) instead of a static Terraform-managed snapshot, so it stays in
    # sync across password rotations without any custom reconciliation logic.
    use_secrets_store_csi_driver = true
    eks_cluster_name             = dependency.eks.outputs.cluster_name
    pod_identity_service_account = local.release_name

    create_wiki_admin_credentials = true
    wiki_admin_secret_name        = "${local.ctx.name}-wiki-admin-credentials"
    wiki_admin_email              = local.flags.admin_email

    hpa_enabled      = local.flags.hpa_enabled
    hpa_min_replicas = local.doc.replica_count
    hpa_max_replicas = local.flags.hpa_max_replicas

    # EKS Auto Mode's built-in ALB controller reads these instead of the
    # (unsupported) annotations on an IngressClass.
    create_ingress_class      = true
    ingress_class_name        = "alb"
    acm_certificate_arn       = dependency.acm.outputs.acm_certificate_arn
    cloudfront_prefix_list_id = dependency.alb_security_group.outputs.cloudfront_prefix_list_id

    expose_ingress_hostname = true
    ingress_name            = local.release_name

    values = [
      file("${get_repo_root()}/_common/docs/base.yaml"),
      yamlencode({
        adot = {
          enabled           = true
          image             = "${dependency.ecr.outputs.repository_urls[local.release.adot_image_repository]}:${local.release.adot_image_tag}"
          serviceName       = local.release_name
          collectorEndpoint = dependency.observability.outputs.collector_endpoint
        }
      }),
      templatefile("${get_repo_root()}/_common/docs/env-values.yaml.tpl", merge(local.flags, {
        replica_count      = local.doc.replica_count
        resources_preset   = local.doc.resources_preset
        pdb_create         = local.doc.pdb_create
        pdb_min_available  = try(local.doc.pdb_min_available, 1)
        db_host            = dependency.rds.outputs.cluster_endpoint
        db_user            = local.rds.master_username
        rds_ca_secret_name = "wiki-rds-ca"
        db_name            = local.rds.database_name
        rds_secret_name    = local.rds_secret_name
        resources          = local.resource_presets[local.doc.resources_preset]
        image_repository   = dependency.ecr.outputs.repository_urls[local.image_repo]
        image_tag          = local.image_tag
      })),
      templatefile("${get_repo_root()}/_common/docs/ingress.yaml.tpl", {
        hosts = distinct(concat([local.wiki_host, local.ctx.env_domain, "origin.${local.ctx.env_domain}"], local.ctx.extra_domains))
      }),
    ]
  },
  local.flags.helm_timeout != null ? { timeout = local.flags.helm_timeout } : {},
  local.flags.admin_recovery_days != null ? { wiki_admin_secret_recovery_days = local.flags.admin_recovery_days } : {},
)