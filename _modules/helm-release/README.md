# _modules/helm-release
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.73 |
| <a name="requirement_helm"></a> [helm](#requirement\_helm) | ~> 3.3 |
| <a name="requirement_kubernetes"></a> [kubernetes](#requirement\_kubernetes) | ~> 3.5 |
| <a name="requirement_random"></a> [random](#requirement\_random) | ~> 3.6 |
| <a name="requirement_time"></a> [time](#requirement\_time) | ~> 0.9 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.75.0 |
| <a name="provider_helm"></a> [helm](#provider\_helm) | 3.3.0 |
| <a name="provider_kubernetes"></a> [kubernetes](#provider\_kubernetes) | 3.6.0 |
| <a name="provider_random"></a> [random](#provider\_random) | 3.9.1 |
| <a name="provider_time"></a> [time](#provider\_time) | 0.14.2 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_eks_pod_identity_association.rds_secret_reader](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_pod_identity_association) | resource |
| [aws_iam_role.rds_secret_reader](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.rds_secret_reader](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_secretsmanager_secret.wiki_admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret) | resource |
| [aws_secretsmanager_secret_version.wiki_admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_version) | resource |
| [helm_release.this](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) | resource |
| [kubernetes_horizontal_pod_autoscaler_v2.this](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/horizontal_pod_autoscaler_v2) | resource |
| [kubernetes_manifest.ingress_class](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/manifest) | resource |
| [kubernetes_manifest.ingress_class_params](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/manifest) | resource |
| [kubernetes_manifest.rds_secret_provider_class](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/manifest) | resource |
| [kubernetes_namespace_v1.this](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/namespace_v1) | resource |
| [kubernetes_secret_v1.rds_credentials](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/secret_v1) | resource |
| [kubernetes_secret_v1.wiki_admin](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/secret_v1) | resource |
| [random_password.wiki_admin](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [time_sleep.wait_for_ingress](https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/sleep) | resource |
| [time_sleep.wait_for_wiki_admin_secret](https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/sleep) | resource |
| [aws_iam_policy_document.rds_secret_pod_identity_trust](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.rds_secret_read](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_secretsmanager_secret_version.rds_master_user](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/secretsmanager_secret_version) | data source |
| [aws_secretsmanager_secret_version.wiki_admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/secretsmanager_secret_version) | data source |
| [kubernetes_ingress_v1.this](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/data-sources/ingress_v1) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_acm_certificate_arn"></a> [acm\_certificate\_arn](#input\_acm\_certificate\_arn) | ACM certificate ARN for the ALB HTTPS listener. Required when create\_ingress\_class is true. | `string` | `null` | no |
| <a name="input_atomic"></a> [atomic](#input\_atomic) | Roll back the release automatically on failure. | `bool` | `false` | no |
| <a name="input_chart"></a> [chart](#input\_chart) | Helm chart name. | `string` | n/a | yes |
| <a name="input_chart_version"></a> [chart\_version](#input\_chart\_version) | Helm chart version to pin. | `string` | n/a | yes |
| <a name="input_cloudfront_prefix_list_id"></a> [cloudfront\_prefix\_list\_id](#input\_cloudfront\_prefix\_list\_id) | CloudFront origin-facing managed prefix list ID used to restrict ALB ingress. | `string` | `null` | no |
| <a name="input_create_ingress_class"></a> [create\_ingress\_class](#input\_create\_ingress\_class) | Create the EKS Auto Mode IngressClassParams and IngressClass for the built-in ALB controller. | `bool` | `false` | no |
| <a name="input_create_namespace"></a> [create\_namespace](#input\_create\_namespace) | Create the Kubernetes namespace if it does not already exist. | `bool` | `true` | no |
| <a name="input_create_wiki_admin_credentials"></a> [create\_wiki\_admin\_credentials](#input\_create\_wiki\_admin\_credentials) | Generate an initial Wiki.js admin password, store it with the admin email in an AWS Secrets Manager secret, and sync the password into a Kubernetes Secret referenced via the chart's `admin.existingSecret` value. The email is passed through `wiki_admin_email`. | `bool` | `false` | no |
| <a name="input_eks_cluster_name"></a> [eks\_cluster\_name](#input\_eks\_cluster\_name) | Name of the EKS cluster to register the Pod Identity association against. Required when use\_secrets\_store\_csi\_driver is true. | `string` | `null` | no |
| <a name="input_expose_ingress_hostname"></a> [expose\_ingress\_hostname](#input\_expose\_ingress\_hostname) | Read back the hostname of a Kubernetes Ingress created by this release (e.g. an ALB DNS name) once it's provisioned, exposed via the `ingress_hostname` output. | `bool` | `false` | no |
| <a name="input_hpa_enabled"></a> [hpa\_enabled](#input\_hpa\_enabled) | Create a HorizontalPodAutoscaler for the release's Deployment (the Wiki.js chart has no built-in HPA). | `bool` | `false` | no |
| <a name="input_hpa_max_replicas"></a> [hpa\_max\_replicas](#input\_hpa\_max\_replicas) | Maximum replicas for the HPA. | `number` | `2` | no |
| <a name="input_hpa_min_replicas"></a> [hpa\_min\_replicas](#input\_hpa\_min\_replicas) | Minimum replicas for the HPA. | `number` | `1` | no |
| <a name="input_hpa_target_cpu"></a> [hpa\_target\_cpu](#input\_hpa\_target\_cpu) | Target average CPU utilization (%) for the HPA. | `number` | `60` | no |
| <a name="input_hpa_target_memory"></a> [hpa\_target\_memory](#input\_hpa\_target\_memory) | Target average memory utilization (%) for the HPA. | `number` | `75` | no |
| <a name="input_ingress_class_name"></a> [ingress\_class\_name](#input\_ingress\_class\_name) | Name of the IngressClass / IngressClassParams to create. | `string` | `"alb"` | no |
| <a name="input_ingress_name"></a> [ingress\_name](#input\_ingress\_name) | Name of the Kubernetes Ingress resource to read back when `expose_ingress_hostname` is true. Required when `expose_ingress_hostname` is set. | `string` | `null` | no |
| <a name="input_namespace"></a> [namespace](#input\_namespace) | Kubernetes namespace for the release. | `string` | `"default"` | no |
| <a name="input_pod_identity_service_account"></a> [pod\_identity\_service\_account](#input\_pod\_identity\_service\_account) | Name of the Kubernetes ServiceAccount (created by the Helm chart) that reads the RDS secret via the Secrets Store CSI Driver. Required when use\_secrets\_store\_csi\_driver is true. | `string` | `null` | no |
| <a name="input_rds_master_user_secret_arn"></a> [rds\_master\_user\_secret\_arn](#input\_rds\_master\_user\_secret\_arn) | ARN of the AWS Secrets Manager secret holding the RDS master user credentials (the rds-aurora module's `cluster_master_user_secret[0].secret_arn` output, populated when `manage_master_user_password = true`). When set, a Kubernetes Secret named `rds_secret_name` is created in `namespace` with the password under key `rds_secret_key`, removing the need to create it manually. | `string` | `null` | no |
| <a name="input_rds_secret_key"></a> [rds\_secret\_key](#input\_rds\_secret\_key) | Key within the created Kubernetes Secret's data map that holds the password. | `string` | `"password"` | no |
| <a name="input_rds_secret_name"></a> [rds\_secret\_name](#input\_rds\_secret\_name) | Name of the Kubernetes Secret to create from the RDS master user secret. Required when `rds_master_user_secret_arn` is set. | `string` | `null` | no |
| <a name="input_release_name"></a> [release\_name](#input\_release\_name) | Helm release name. | `string` | n/a | yes |
| <a name="input_repository"></a> [repository](#input\_repository) | Helm chart OCI repository URL (e.g. oci://ghcr.io/requarks/charts). | `string` | n/a | yes |
| <a name="input_timeout"></a> [timeout](#input\_timeout) | Time in seconds to wait for Helm operations to complete. | `number` | `600` | no |
| <a name="input_use_secrets_store_csi_driver"></a> [use\_secrets\_store\_csi\_driver](#input\_use\_secrets\_store\_csi\_driver) | When true (and rds\_master\_user\_secret\_arn is set), skip the static Terraform-managed Kubernetes Secret snapshot and instead grant the release's service account access to the RDS secret via EKS Pod Identity, backed by a SecretProviderClass (AWS Secrets Store CSI Driver) that continuously syncs the current password into rds\_secret\_name. Requires eks\_cluster\_name and pod\_identity\_service\_account. | `bool` | `false` | no |
| <a name="input_values"></a> [values](#input\_values) | List of raw YAML values strings (equivalent to -f values.yaml). Rendered in order; later entries override earlier ones. | `list(string)` | `[]` | no |
| <a name="input_wait"></a> [wait](#input\_wait) | Wait until all Kubernetes resources are in a ready state. | `bool` | `true` | no |
| <a name="input_wiki_admin_email"></a> [wiki\_admin\_email](#input\_wiki\_admin\_email) | Email address for the initial Wiki.js root administrator account (created on first boot against an empty database). | `string` | `"admin@example.com"` | no |
| <a name="input_wiki_admin_password_length"></a> [wiki\_admin\_password\_length](#input\_wiki\_admin\_password\_length) | Length of the randomly generated initial Wiki.js admin password. | `number` | `24` | no |
| <a name="input_wiki_admin_secret_name"></a> [wiki\_admin\_secret\_name](#input\_wiki\_admin\_secret\_name) | Name for the AWS Secrets Manager secret and matching Kubernetes Secret holding the initial Wiki.js admin credentials. Must be a valid Kubernetes DNS subdomain because it is used unchanged for both resources. Required when `create_wiki_admin_credentials` is true. | `string` | `null` | no |
| <a name="input_wiki_admin_secret_recovery_window_in_days"></a> [wiki\_admin\_secret\_recovery\_window\_in\_days](#input\_wiki\_admin\_secret\_recovery\_window\_in\_days) | Number of days AWS Secrets Manager waits before permanently deleting the Wiki.js admin credentials secret after destruction. Set to 0 to delete immediately (useful for ephemeral/dev environments). | `number` | `0` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ingress_hostname"></a> [ingress\_hostname](#output\_ingress\_hostname) | Hostname of the load balancer backing the release's Ingress (e.g. an ALB DNS name), when `expose_ingress_hostname` is true. Null otherwise, or if the load balancer isn't provisioned yet. |
| <a name="output_release_name"></a> [release\_name](#output\_release\_name) | Helm release name. |
| <a name="output_release_namespace"></a> [release\_namespace](#output\_release\_namespace) | Kubernetes namespace of the Helm release. |
| <a name="output_release_status"></a> [release\_status](#output\_release\_status) | Current status of the Helm release. |
| <a name="output_wiki_admin_secret_arn"></a> [wiki\_admin\_secret\_arn](#output\_wiki\_admin\_secret\_arn) | ARN of the AWS Secrets Manager secret holding the initial Wiki.js admin credentials (email and password), when `create_wiki_admin_credentials` is true. Null otherwise. |
