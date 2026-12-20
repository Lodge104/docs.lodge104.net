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
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.5"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.9"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

# Namespace is managed here (instead of via helm's create_namespace) so that
# it's guaranteed to exist before the RDS credentials Secret below is created.
resource "kubernetes_namespace_v1" "this" {
  count = var.create_namespace ? 1 : 0

  metadata {
    name = var.namespace
  }
}

# Optionally sync the RDS-managed master user password (AWS Secrets Manager)
# into a Kubernetes Secret the chart's externalDatabase.parameters
# existingSecret can reference, instead of requiring it to be created
# manually. Skipped when use_secrets_store_csi_driver is true, since the
# SecretProviderClass below owns that Secret instead (kept continuously in
# sync, not a static snapshot).
data "aws_secretsmanager_secret_version" "rds_master_user" {
  count = var.rds_master_user_secret_arn != null && !var.use_secrets_store_csi_driver ? 1 : 0

  secret_id = var.rds_master_user_secret_arn
}

resource "kubernetes_secret_v1" "rds_credentials" {
  count = var.rds_master_user_secret_arn != null && !var.use_secrets_store_csi_driver ? 1 : 0

  metadata {
    name      = var.rds_secret_name
    namespace = var.namespace
  }

  data = {
    (var.rds_secret_key) = jsondecode(data.aws_secretsmanager_secret_version.rds_master_user[0].secret_string)["password"]
  }

  type = "Opaque"

  depends_on = [kubernetes_namespace_v1.this]
}

# When use_secrets_store_csi_driver is true, grant the release's Kubernetes
# service account read access to the RDS secret via EKS Pod Identity, and
# create a SecretProviderClass that mounts it and keeps rds_secret_name
# synced to the live Secrets Manager value (survives password rotation
# without any custom reconciliation logic or stale credentials).
data "aws_iam_policy_document" "rds_secret_pod_identity_trust" {
  count = var.use_secrets_store_csi_driver ? 1 : 0

  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "rds_secret_reader" {
  count = var.use_secrets_store_csi_driver ? 1 : 0

  # IAM role names are account-wide unique (no region scoping), but
  # namespace/release_name are identical across every environment, which would
  # cause an EntityAlreadyExists collision the moment a second environment
  # tried to create this role. eks_cluster_name is env-scoped.
  name               = "${var.eks_cluster_name}-${var.namespace}-${var.release_name}-rds-secret-reader"
  assume_role_policy = data.aws_iam_policy_document.rds_secret_pod_identity_trust[0].json
}

data "aws_iam_policy_document" "rds_secret_read" {
  count = var.use_secrets_store_csi_driver ? 1 : 0

  statement {
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = [var.rds_master_user_secret_arn]
  }
}

resource "aws_iam_role_policy" "rds_secret_reader" {
  count = var.use_secrets_store_csi_driver ? 1 : 0

  name   = "read-rds-secret"
  role   = aws_iam_role.rds_secret_reader[0].id
  policy = data.aws_iam_policy_document.rds_secret_read[0].json
}

resource "aws_eks_pod_identity_association" "rds_secret_reader" {
  count = var.use_secrets_store_csi_driver ? 1 : 0

  cluster_name    = var.eks_cluster_name
  namespace       = var.namespace
  service_account = var.pod_identity_service_account
  role_arn        = aws_iam_role.rds_secret_reader[0].arn
}

resource "kubernetes_manifest" "rds_secret_provider_class" {
  count = var.use_secrets_store_csi_driver ? 1 : 0

  manifest = {
    apiVersion = "secrets-store.csi.x-k8s.io/v1"
    kind       = "SecretProviderClass"
    metadata = {
      name      = "${var.release_name}-rds"
      namespace = var.namespace
    }
    spec = {
      provider = "aws"
      parameters = {
        usePodIdentity = "true"
        objects = yamlencode([
          {
            objectName = var.rds_master_user_secret_arn
            objectType = "secretsmanager"
            jmesPath = [
              { path = "password", objectAlias = var.rds_secret_key }
            ]
          }
        ])
      }
    }
  }

  depends_on = [aws_eks_pod_identity_association.rds_secret_reader, kubernetes_namespace_v1.this]
}

# Generate the initial Wiki.js administrator password, store it (with the
# configured email) in AWS Secrets Manager, then read the persisted values
# back so the chart consumes them. The password is synced into a Kubernetes
# Secret referenced by the chart's top-level admin.existingSecret value (must
# contain the key "password"). admin.email is passed as a plain value.
resource "random_password" "wiki_admin" {
  count = var.create_wiki_admin_credentials ? 1 : 0

  length           = var.wiki_admin_password_length
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>?"
}

resource "aws_secretsmanager_secret" "wiki_admin" {
  count = var.create_wiki_admin_credentials ? 1 : 0

  name                    = var.wiki_admin_secret_name
  description             = "Initial Wiki.js admin credentials for the ${var.release_name} release."
  recovery_window_in_days = var.wiki_admin_secret_recovery_window_in_days
}

resource "aws_secretsmanager_secret_version" "wiki_admin" {
  count = var.create_wiki_admin_credentials ? 1 : 0

  secret_id = aws_secretsmanager_secret.wiki_admin[0].id
  secret_string = jsonencode({
    email    = var.wiki_admin_email
    password = random_password.wiki_admin[0].result
  })
}

# Secrets Manager is eventually consistent -- reading the version back
# immediately after creation can race and fail with "couldn't find resource",
# so give it a moment to propagate first.
resource "time_sleep" "wait_for_wiki_admin_secret" {
  count = var.create_wiki_admin_credentials ? 1 : 0

  depends_on      = [aws_secretsmanager_secret_version.wiki_admin]
  create_duration = "10s"
}

data "aws_secretsmanager_secret_version" "wiki_admin" {
  count = var.create_wiki_admin_credentials ? 1 : 0

  secret_id = aws_secretsmanager_secret.wiki_admin[0].id

  depends_on = [time_sleep.wait_for_wiki_admin_secret]
}

resource "kubernetes_secret_v1" "wiki_admin" {
  count = var.create_wiki_admin_credentials ? 1 : 0

  metadata {
    name      = var.wiki_admin_secret_name
    namespace = var.namespace
  }

  data = {
    "password" = jsondecode(data.aws_secretsmanager_secret_version.wiki_admin[0].secret_string)["password"]
  }

  type = "Opaque"

  depends_on = [kubernetes_namespace_v1.this]
}

resource "helm_release" "this" {
  name             = var.release_name
  repository       = var.repository
  chart            = var.chart
  version          = var.chart_version
  namespace        = var.namespace
  create_namespace = false
  timeout          = var.timeout
  wait             = var.wait
  atomic           = var.atomic

  values = concat(
    var.values,
    var.create_wiki_admin_credentials ? [
      yamlencode({
        admin = {
          email          = var.wiki_admin_email
          existingSecret = kubernetes_secret_v1.wiki_admin[0].metadata[0].name
        }
      })
    ] : []
  )

  depends_on = [
    kubernetes_namespace_v1.this,
    kubernetes_secret_v1.rds_credentials,
    kubernetes_secret_v1.wiki_admin,
  ]
}


# EKS Auto Mode's built-in ALB controller takes load-balancer-wide settings
# from an IngressClassParams, not from annotations on the IngressClass.
resource "kubernetes_manifest" "ingress_class_params" {
  count = var.create_ingress_class ? 1 : 0

  manifest = {
    apiVersion = "eks.amazonaws.com/v1"
    kind       = "IngressClassParams"
    metadata = {
      name = var.ingress_class_name
    }
    spec = {
      scheme          = "internet-facing"
      targetType      = "ip"
      certificateARNs = [var.acm_certificate_arn]
      loadBalancerAttributes = {
        "idle_timeout.timeout_seconds" = "120"
        "routing.http2.enabled"        = "true"
      }
      # Only CloudFront's origin-facing IPs may reach the ALB; direct hits
      # would bypass CloudFront/WAF.
      prefixListsIDs = [var.cloudfront_prefix_list_id]
    }
  }
}

resource "kubernetes_manifest" "ingress_class" {
  count = var.create_ingress_class ? 1 : 0

  manifest = {
    apiVersion = "networking.k8s.io/v1"
    kind       = "IngressClass"
    metadata = {
      name = var.ingress_class_name
      annotations = {
        "ingressclass.kubernetes.io/is-default-class" = "true"
      }
    }
    spec = {
      controller = "eks.amazonaws.com/alb"
      parameters = {
        apiGroup = "eks.amazonaws.com"
        kind     = "IngressClassParams"
        name     = var.ingress_class_name
      }
    }
  }

  depends_on = [kubernetes_manifest.ingress_class_params]
}

# The Wiki.js chart has no HPA support of its own, so the release's Deployment
# is scaled here. metrics-server (enabled in eks-addons) supplies the
# cpu/memory utilization metrics.
resource "kubernetes_horizontal_pod_autoscaler_v2" "this" {
  count = var.hpa_enabled ? 1 : 0

  metadata {
    name      = var.release_name
    namespace = var.namespace
  }

  spec {
    min_replicas = var.hpa_min_replicas
    max_replicas = var.hpa_max_replicas

    scale_target_ref {
      api_version = "apps/v1"
      kind        = "Deployment"
      name        = var.release_name
    }

    metric {
      type = "Resource"
      resource {
        name = "cpu"
        target {
          type                = "Utilization"
          average_utilization = var.hpa_target_cpu
        }
      }
    }

    metric {
      type = "Resource"
      resource {
        name = "memory"
        target {
          type                = "Utilization"
          average_utilization = var.hpa_target_memory
        }
      }
    }
  }

  depends_on = [helm_release.this]
}

# The load balancer backing a Kubernetes Ingress (e.g. an ALB provisioned by
# the AWS Load Balancer Controller) isn't necessarily ready the instant helm
# reports the release as installed -- give it time to actually provision
# before reading its hostname back.
resource "time_sleep" "wait_for_ingress" {
  count = var.expose_ingress_hostname ? 1 : 0

  depends_on      = [helm_release.this]
  create_duration = "120s"
}

data "kubernetes_ingress_v1" "this" {
  count = var.expose_ingress_hostname ? 1 : 0

  metadata {
    name      = var.ingress_name
    namespace = var.namespace
  }

  depends_on = [time_sleep.wait_for_ingress]
}