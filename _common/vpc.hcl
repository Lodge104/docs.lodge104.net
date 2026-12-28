# -----------------------------------------------------------------------------
# vpc – env VPC (public / private / intra subnets across 3 AZs, flow logs).
#
# Env-level knob: `vpc_cidr` in <env>/env.hcl. All subnets are carved out of it
# with cidrsubnet(), so tuning the network = edit that env's env.hcl.
#
# Full Terragrunt fragment included by <env>/<region>/vpc/terragrunt.hcl. Env
# shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx  = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
  cidr = local.ctx.env_vars.vpc_cidr

  # Tag required by the AWS Load Balancer Controller to auto-discover subnets
  # for this env's EKS cluster.
  cluster_tag = { "kubernetes.io/cluster/${local.ctx.name}" = "shared" }
}

terraform {
  source = "tfr:///terraform-aws-modules/vpc/aws?version=5.13.0"
}

inputs = {
  name = local.ctx.name
  cidr = local.cidr

  azs             = ["${local.ctx.region}a", "${local.ctx.region}b", "${local.ctx.region}c"]
  private_subnets = [for n in [1, 2, 3] : cidrsubnet(local.cidr, 8, n)]
  public_subnets  = [for n in [101, 102, 103] : cidrsubnet(local.cidr, 8, n)]
  intra_subnets   = [for n in [201, 202, 203] : cidrsubnet(local.cidr, 8, n)]

  # No NAT Gateway -- cost optimization decision, see issue #32. EKS Auto
  # Mode nodes run in the private subnets and reach AWS services through
  # the VPC endpoints in _common/vpc-endpoints.hcl, and other internet hosts
  # over IPv6 (see below); the internet-facing ALB uses the public subnets. RDS remains on private subnets with no
  # default route to the internet.
  enable_nat_gateway = false
  single_nat_gateway = false

  # IPv6: the EKS cluster is IPv6 (see _common/eks.hcl), so pods get globally
  # routable IPv6 addresses. Private subnets reach the internet over IPv6 only,
  # through a free egress-only internet gateway (the module adds the ::/0
  # route), which is how Wiki.js reaches IPv6-enabled hosts such as the
  # Cognito issuer and id.lodge104.net without a NAT. IPv4-only hosts remain
  # unreachable. The VPC gets an Amazon-provided /56; each subnet takes a /64.
  enable_ipv6            = true
  create_egress_only_igw = true

  public_subnet_ipv6_prefixes  = [101, 102, 103]
  private_subnet_ipv6_prefixes = [1, 2, 3]
  intra_subnet_ipv6_prefixes   = [201, 202, 203]

  public_subnet_assign_ipv6_address_on_creation  = true
  private_subnet_assign_ipv6_address_on_creation = true
  intra_subnet_assign_ipv6_address_on_creation   = true

  # Public IPs are only relevant to the public subnets (ALB); Auto Mode nodes
  # are in private subnets with advancedNetworking.associatePublicIPAddress
  # disabled.
  map_public_ip_on_launch = true

  enable_dns_hostnames = true
  enable_dns_support   = true

  # VPC Flow Logs
  enable_flow_log                      = true
  create_flow_log_cloudwatch_log_group = true
  create_flow_log_cloudwatch_iam_role  = true
  # Bound the flow log CloudWatch Logs group's storage cost -- default
  # (module) behavior retains logs indefinitely.
  flow_log_cloudwatch_log_group_retention_in_days = 14

  # Subnet tags required for EKS Auto Mode's built-in load-balancing
  # capability (public = internet-facing ALB, private = internal ALB/nodes).
  public_subnet_tags  = merge({ "kubernetes.io/role/elb" = 1 }, local.cluster_tag)
  private_subnet_tags = merge({ "kubernetes.io/role/internal-elb" = 1 }, local.cluster_tag)
}
