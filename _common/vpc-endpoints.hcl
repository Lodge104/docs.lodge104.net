# -----------------------------------------------------------------------------
# vpc-endpoints – private AWS service access for the Auto Mode clusters.
#
# Auto Mode managed nodes run in private subnets with no NAT Gateway, so all
# AWS API traffic (image pulls, EKS Auth/STS, Secrets Manager, CloudWatch
# Logs, EC2/ELB/ACM/Auto Scaling for the controllers) goes through VPC
# endpoints. The S3 gateway endpoint is free and covers ECR image layers.
#
# Full Terragrunt fragment included by <env>/<region>/vpc-endpoints/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals

  # Interface endpoints needed by the cluster, controllers and workloads:
  #   ecr.api / ecr.dkr  – pull images from ECR (incl. the Wiki.js mirror)
  #   eks / eks-auth     – node registration and Pod Identity
  #   sts                – SDK credential flows (regional STS)
  #   logs / monitoring  – CloudWatch Logs and Metrics (Container Insights)
  #   secretsmanager     – Secrets Store CSI driver
  #   ec2                – EKS Auto Mode networking and AMI metadata
  #   elasticloadbalancing – Auto Mode ALB controller
  #   acm                – certificate discovery by the ALB controller
  #   autoscaling        – EKS / Cluster Autoscaler integration
#   email-smtp         – SES SMTP (Wiki.js mail); SMTP ports are opened below
  #   eks-vpc-resource-controller is not required (Auto Mode manages ENIs)
  interface_services = [
    "ec2",
    "ecr.api",
    "ecr.dkr",
    "eks",
    "eks-auth",
    "sts",
    "logs",
    "monitoring",
    "xray",
    "secretsmanager",
    "elasticloadbalancing",
    "acm",
    "autoscaling",
    "email-smtp",
  ]
}

terraform {
  source = "${get_repo_root()}//_modules/vpc-endpoints"
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    vpc_id                  = "vpc-00000000000000000"
    vpc_cidr_block          = "10.0.0.0/16"
    private_subnets         = ["subnet-00000000000000001", "subnet-00000000000000002", "subnet-00000000000000003"]
    private_route_table_ids = ["rtb-00000000000000001", "rtb-00000000000000002", "rtb-00000000000000003"]
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

inputs = {
  name               = local.ctx.name
  region             = local.ctx.region
  vpc_id             = dependency.vpc.outputs.vpc_id
  vpc_cidr           = dependency.vpc.outputs.vpc_cidr_block
  subnet_ids         = dependency.vpc.outputs.private_subnets
  route_table_ids    = dependency.vpc.outputs.private_route_table_ids
  interface_services = local.interface_services
}
