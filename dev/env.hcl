locals {
  env = "dev"

  # Environment-specific network and workload sizing.
  vpc_cidr = "10.10.0.0/16"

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
    replica_count    = 2
    resources_preset = "small"
    pdb_create       = false

    # Dev is the lean env: no HPA, no explicit resource requests/limits,
    # chart-default install behavior and immediate admin-secret deletion on
    # destroy.
    hpa_enabled                          = false
    resource_limits                      = false
    helm_timeout                         = null
    admin_secret_recovery_window_in_days = null
  }
}
