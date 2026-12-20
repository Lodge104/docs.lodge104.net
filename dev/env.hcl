locals {
  env = "dev"

  # Environment-specific network and workload sizing.
  vpc_cidr = "10.10.0.0/16"

  eks_node_groups = {
    general = {
      min_size     = 2
      max_size     = 3
      desired_size = 2
      # Graviton -- matches the arm64 AMI default in _common/eks.hcl. See
      # issue #32.
      instance_types = ["t4g.medium"]
      capacity_type  = "SPOT"
    }
  }

  # No Cluster Autoscaler ASG discovery tags on dev's node groups.
  eks_cluster_autoscaler_tags = false

  rds_instances = {
    writer = { instance_class = "db.serverless" }
  }

  rds_scaling = {
    min_capacity             = 0
    max_capacity             = 4
    seconds_until_auto_pause = 300
  }

  # Dev has no destroy-time final-snapshot hook (skip_final_snapshot only).
  rds_destroy_snapshot_hook = false

  docs = {
    replica_count            = 2
    resources_preset         = "small"
    persistence_size         = "5Gi"
    pdb_create               = false
    pod_anti_affinity_preset = "hard"

    # Dev is the lean env: no HPA, no explicit resource requests/limits,
    # chart-default install behavior and immediate admin-secret deletion on
    # destroy.
    hpa_enabled                          = false
    resource_limits                      = false
    helm_timeout                         = null
    admin_secret_recovery_window_in_days = null
  }
}
