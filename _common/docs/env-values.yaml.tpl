# Per-environment Wiki.js chart values.
replicaCount: ${replica_count}

admin:
  email: ${admin_email}

externalDatabase:
  parameters:
    host: "${db_host}"
    port: 5432
    database: ${db_name}
    user: ${db_user}
    existingSecret: ${rds_secret_name}
    existingSecretPasswordKey: password
  # Aurora's TLS endpoint presents an Amazon-issued certificate. Without a
  # CA secret the chart uses the container's system roots with full hostname
  # verification (rejectUnauthorized stays true).
  #
  # NOTE: this must live in the same values block as `parameters`. Helm
  # replaces a map key wholesale when a later -f file sets it, so a nested
  # `ssl:` in an earlier block (base.yaml) would be reset to the chart default
  # (enabled: false) by this block's `parameters`.
  ssl:
    enabled: true

%{ if persistence_enabled }# Local Disk storage targets and Git targets without a remote keep their
# working copy under /wiki/data, so they need a shared ReadWriteMany claim.
persistence:
  enabled: true
  storageClass: efs-sc
  accessModes:
    - ReadWriteMany
  size: ${persistence_size}
%{ else }# No persistent data volume: /wiki/data is a per-replica cache, which is
# rebuilt from the database / Git remote. Required for a clean rolling
# deploy on EFS with multiple replicas.
persistence:
  enabled: false
%{ endif }

podDisruptionBudget:
  enabled: ${pdb_create}
%{ if pdb_create }  minAvailable: ${pdb_min_available}
%{ endif }

affinity:
  podAntiAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      - labelSelector:
          matchLabels:
            app.kubernetes.io/name: wiki
            app.kubernetes.io/instance: wiki
            app.kubernetes.io/component: wiki
        topologyKey: kubernetes.io/hostname

%{ if resource_limits }resources:
  requests:
    cpu: ${resources.requests.cpu}
    memory: ${resources.requests.memory}
  limits:
    cpu: ${resources.limits.cpu}
    memory: ${resources.limits.memory}
%{ endif }