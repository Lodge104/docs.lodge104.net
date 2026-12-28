# Per-environment Wiki.js chart values.
replicaCount: ${replica_count}

image:
  # Private ECR mirror (Auto Mode nodes have no internet egress).
  repository: ${image_repository}
  tag: ${image_tag}

admin:
  email: ${admin_email}

externalDatabase:
  parameters:
    host: "${db_host}"
    port: 5432
    database: ${db_name}
    user: ${db_user}
    # The password is read from the CSI-mounted Secrets Manager file via
    # DB_PASS_FILE (see extraEnv below), not from a synced Kubernetes Secret.
    password: unused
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
    # Verify Aurora's certificate against the RDS global CA bundle mounted
    # from the Kubernetes Secret created by _modules/helm-release.
    existingSecret: ${rds_ca_secret_name}
    caKey: ca.crt

# No persistent data volume: /wiki/data is a per-replica cache, which is
# rebuilt from the database / Git remote. Auto Mode nodes are replaced often
# (14-day expiry), so no persistent volume is used.
persistence:
  enabled: false

podDisruptionBudget:
  enabled: ${pdb_create}
%{ if pdb_create }  minAvailable: ${pdb_min_available}
%{ endif }

affinity:
  podAntiAffinity:
    preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 100
        podAffinityTerm:
          labelSelector:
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

# Read the RDS password directly from the file written by the Secrets Store
# CSI driver (mounted at /mnt/secrets-store/rds/password). This avoids
# depending on the managed add-on's secretObjects sync, which has a known
# configuration-propagation bug (aws/secrets-store-csi-driver-provider-aws
# #597).
extraEnv:
  - name: DB_PASS_FILE
    value: /mnt/secrets-store/rds/password
