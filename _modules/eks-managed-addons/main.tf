terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73"
    }
  }
}

# Look up the latest compatible version of each managed add-on.
data "aws_eks_addon_version" "this" {
  for_each = toset(concat(
    var.metrics_server ? ["metrics-server"] : [],
    var.secrets_store_csi_driver_provider ? ["aws-secrets-store-csi-driver-provider"] : [],
    var.cloudwatch_observability ? ["amazon-cloudwatch-observability"] : [],
  ))

  addon_name         = each.value
  kubernetes_version = var.cluster_version
  most_recent        = true
}

resource "aws_eks_addon" "metrics_server" {
  count = var.metrics_server ? 1 : 0

  cluster_name  = var.cluster_name
  addon_name    = "metrics-server"
  addon_version = data.aws_eks_addon_version.this["metrics-server"].version
}

# The AWS provider for the Secrets Store CSI Driver. The managed add-on
# bundles the core CSI driver, which runs as a DaemonSet on Auto Mode nodes.
resource "aws_eks_addon" "secrets_store_csi_driver_provider" {
  count = var.secrets_store_csi_driver_provider ? 1 : 0

  cluster_name  = var.cluster_name
  addon_name    = "aws-secrets-store-csi-driver-provider"
  addon_version = data.aws_eks_addon_version.this["aws-secrets-store-csi-driver-provider"].version

  configuration_values = jsonencode({
    secrets-store-csi-driver = {
      # tokenRequests let the provider authenticate to AWS with the pod's
      # service-account token. The default audience is sts.amazonaws.com
      # (IRSA); add the EKS Pod Identity audience used by Auto Mode.
      tokenRequests = [
        { audience = "pods.eks.amazonaws.com" }
      ]
      enableSecretRotation = true
      rotationPollInterval = "2m"
    }
  })
}

# CloudWatch Observability (Container Insights) with Pod Identity for the
# cloudwatch-agent service account, so logs/metrics survive pod deletion.
resource "aws_iam_role" "cloudwatch_observability" {
  count = var.cloudwatch_observability ? 1 : 0

  name = "${var.cluster_name}-cloudwatch-observability"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "pods.eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "cloudwatch_observability_agent" {
  count = var.cloudwatch_observability ? 1 : 0

  role       = aws_iam_role.cloudwatch_observability[0].name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_role_policy_attachment" "cloudwatch_observability_xray" {
  count = var.cloudwatch_observability ? 1 : 0

  role       = aws_iam_role.cloudwatch_observability[0].name
  policy_arn = "arn:aws:iam::aws:policy/AWSXrayWriteOnlyAccess"
}

resource "aws_eks_addon" "cloudwatch_observability" {
  count = var.cloudwatch_observability ? 1 : 0

  cluster_name  = var.cluster_name
  addon_name    = "amazon-cloudwatch-observability"
  addon_version = data.aws_eks_addon_version.this["amazon-cloudwatch-observability"].version

  pod_identity_association {
    role_arn        = aws_iam_role.cloudwatch_observability[0].arn
    service_account = "cloudwatch-agent"
  }

  depends_on = [
    aws_iam_role_policy_attachment.cloudwatch_observability_agent,
    aws_iam_role_policy_attachment.cloudwatch_observability_xray,
  ]
}
