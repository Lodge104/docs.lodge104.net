output "addon_versions" {
  description = "Resolved managed add-on versions."
  value       = { for k, v in data.aws_eks_addon_version.this : k => v.version }
}
