variable "name" {
  description = "Name prefix for the endpoints and security group."
  type        = string
}

variable "region" {
  description = "AWS region."
  type        = string
}

variable "vpc_id" {
  description = "VPC to create the endpoints in."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR allowed to reach the interface endpoints over HTTPS."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for the interface endpoints (private subnets, one per AZ)."
  type        = list(string)
}

variable "route_table_ids" {
  description = "Route tables associated with the S3 gateway endpoint."
  type        = list(string)
}

variable "interface_services" {
  description = "AWS service suffixes for interface endpoints (e.g. ec2, ecr.api, secretsmanager)."
  type        = list(string)
}
