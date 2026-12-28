terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73"
    }
  }
}

# This module exists only to surface the prefix list ID as a Terraform output
# from a stack that has a real state file, so dependents (the docs stack) can
# read it through a Terragrunt dependency.
data "aws_ec2_managed_prefix_list" "this" {
  id = var.prefix_list_id
}
