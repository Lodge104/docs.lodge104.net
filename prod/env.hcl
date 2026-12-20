locals {
  env = "prod"

  cloudfront_origin_read_timeout = 180

  # Serves docs.<domain> as the canonical hostname.
  serves_root_domain = true

  cloudfront_access_logs = true

  # Environment-specific network and workload sizing.
  vpc_cidr = "10.0.0.0/16"

  rds_instances = {
    writer  = { instance_class = "db.serverless" }
    reader1 = { instance_class = "db.serverless" }
    # reader2 dropped -- moderate-HA cost optimization decision, see
    # issue #32. writer + 1 reader retained for read scale-out/failover.
  }

  rds_scaling = {
    min_capacity = 0
    # Lowered from 64 to 32 ACU to match the 2-instance (writer + 1
    # reader) topology instead of 3. See issue #32.
    max_capacity = 32
  }

  # Data-protection settings (RDS deletion protection, final snapshot,
  # 30-day backups) default from is_prod in _common/rds.hcl -- set rds_*
  # here only to deviate from them.

  docs = {
    replica_count    = 2
    resources_preset = "large"
    pdb_create       = true
  }
}
