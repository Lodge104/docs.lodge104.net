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
  }
}

# The standalone CloudWatch Agent chart uses IRSA for the agent service
# account. This is the collector's identity, not the application's.
resource "aws_iam_role" "collector" {
  name = "${var.cluster_name}-otel-collector"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = var.oidc_provider_arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${var.oidc_provider}:sub" = "system:serviceaccount:amazon-cloudwatch:cloudwatch-agent"
          "${var.oidc_provider}:aud" = "sts.amazonaws.com"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "collector" {
  role       = aws_iam_role.collector.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

locals {
  # The chart combines repositoryDomainMap["public"] with the repository name
  # to build the full image reference, so point it at the private ECR mirror.
  agent_registry    = split("/", var.agent_repository)[0]
  agent_image_name  = trimprefix(var.agent_repository, "${local.agent_registry}/")
  operator_registry = split("/", var.operator_repository)[0]
  operator_name     = trimprefix(var.operator_repository, "${local.operator_registry}/")
}

resource "helm_release" "cwagent" {
  name             = "cwagent"
  repository       = "https://aws-observability.github.io/helm-charts"
  chart            = "amazon-cloudwatch-observability"
  version          = var.chart_version
  namespace        = "amazon-cloudwatch"
  create_namespace = true
  atomic           = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      clusterName = var.cluster_name
      region      = var.region

      manager = {
        image = {
          repository = local.operator_name
          tag        = var.operator_tag
          repositoryDomainMap = {
            public = local.operator_registry
          }
        }
      }

      agent = {
        image = {
          repository = local.agent_image_name
          tag        = var.agent_tag
          repositoryDomainMap = {
            public = local.agent_registry
          }
        }
        config = {
          agent = {
            region = var.region
          }
          opentelemetry = {
            collect = {
              otlp = {
                grpc_endpoint = "0.0.0.0:4317"
                http_endpoint = "0.0.0.0:4318"
              }
            }
          }
        }
      }

      # Only the Linux agent DaemonSet; the chart otherwise also renders two
      # Windows agents (inert on this Linux-only cluster) and a cluster scraper.
      agents = [
        { name = "cloudwatch-agent" }
      ]

      containerLogs         = { enabled = false }
      dcgmExporter          = { enabled = false }
      neuronMonitor         = { enabled = false }
      otelContainerInsights = { enabled = false }
      containerInsights     = { enabled = false }
      applicationSignals    = { enabled = false }
    })
  ]

  depends_on = [aws_iam_role_policy_attachment.collector]
}

# The chart does not expose annotations on the agent ServiceAccount, so add
# the IRSA annotation after the release creates it.
resource "kubernetes_annotations" "collector" {
  api_version = "v1"
  kind        = "ServiceAccount"

  metadata {
    name      = "cloudwatch-agent"
    namespace = "amazon-cloudwatch"
  }

  annotations = {
    "eks.amazonaws.com/role-arn" = aws_iam_role.collector.arn
  }

  depends_on = [helm_release.cwagent]
}

# Restart the agent pods so they pick up the new ServiceAccount annotation.
resource "kubernetes_annotations" "collector_restart" {
  api_version = "apps/v1"
  kind        = "DaemonSet"

  metadata {
    name      = "cloudwatch-agent"
    namespace = "amazon-cloudwatch"
  }

  annotations = {
    "omni.lodge104.net/irsa-role" = aws_iam_role.collector.arn
  }

  depends_on = [kubernetes_annotations.collector]
}