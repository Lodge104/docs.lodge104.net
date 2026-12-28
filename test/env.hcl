locals {
  env = "test"

  cloudfront_origin_read_timeout = 180

  # Environment-specific network and workload sizing.
  vpc_cidr = "10.20.0.0/16"

  rds_instances = {
    writer  = { instance_class = "db.serverless" }
    reader1 = { instance_class = "db.serverless" }
  }

  rds_scaling = {
    min_capacity = 0
    max_capacity = 16
  }

  docs = {
    replica_count    = 2
    resources_preset = "medium"
    pdb_create       = true
  }
}
