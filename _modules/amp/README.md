# _modules/amp
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 6.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_cloudwatch_log_group.scraper](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_prometheus_scraper.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/prometheus_scraper) | resource |
| [aws_prometheus_scraper_logging_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/prometheus_scraper_logging_configuration) | resource |
| [aws_prometheus_workspace.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/prometheus_workspace) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_eks_cluster_arn"></a> [eks\_cluster\_arn](#input\_eks\_cluster\_arn) | ARN of the EKS cluster the scraper collects metrics from. | `string` | n/a | yes |
| <a name="input_eks_cluster_security_group_id"></a> [eks\_cluster\_security\_group\_id](#input\_eks\_cluster\_security\_group\_id) | Security group ID of the EKS cluster (cluster\_security\_group\_id), attached to the scraper's cross-account ENIs. | `string` | n/a | yes |
| <a name="input_log_retention_days"></a> [log\_retention\_days](#input\_log\_retention\_days) | CloudWatch Logs retention for the scraper's own collector/service-discovery logs. | `number` | `14` | no |
| <a name="input_scrape_interval"></a> [scrape\_interval](#input\_scrape\_interval) | How often the managed scraper collects metrics. | `string` | `"30s"` | no |
| <a name="input_subnet_ids"></a> [subnet\_ids](#input\_subnet\_ids) | Subnet IDs that must be associated with the EKS cluster's VPC config (resourcesVpcConfig.subnetIds) -- the scraper's ENIs are created here, and AMP rejects subnets the cluster isn't actually configured with. | `list(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to the AMP workspace. | `map(string)` | `{}` | no |
| <a name="input_workspace_alias"></a> [workspace\_alias](#input\_workspace\_alias) | Alias for the Amazon Managed Service for Prometheus (AMP) workspace. | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_scraper_id"></a> [scraper\_id](#output\_scraper\_id) | ID of the AMP managed scraper. |
| <a name="output_scraper_role_arn"></a> [scraper\_role\_arn](#output\_scraper\_role\_arn) | ARN of the IAM role the managed scraper uses to discover/collect/produce metrics. |
| <a name="output_workspace_arn"></a> [workspace\_arn](#output\_workspace\_arn) | ARN of the AMP workspace. |
| <a name="output_workspace_endpoint"></a> [workspace\_endpoint](#output\_workspace\_endpoint) | Prometheus-compatible query endpoint for the AMP workspace. |
| <a name="output_workspace_id"></a> [workspace\_id](#output\_workspace\_id) | ID of the AMP workspace. |
