# `_common/` – shared Terragrunt configuration

Every stack under `dev/`, `test/`, `prod/` and `global/` is a **thin shim**.
All logic lives here, so a routine change means editing **one file** in this
folder, and that change applies to every env at once.

```hcl
# <env>/<region>/<stack>/terragrunt.hcl  (or global/<stack>/terragrunt.hcl)
include "root" {
  path = find_in_parent_folders("root.hcl")     # remote state + provider
}

include "common" {
  path = "${get_repo_root()}/_common/<stack>.hcl" # source, deps, inputs
}

inputs = {}                                      # real one-off overrides only
```

## Layout

| Path | What it is |
|---|---|
| `../root.hcl` | Remote state (S3 key = stack path) and the generated `aws` provider. |
| `../project.hcl` | Project constants: `project_name`, `domain`, `parent_zone_id`. |
| `../<env>/env.hcl` | **Env-level knobs** (sizing, flags). Only values that differ from the `_common` defaults. |
| `../<env>/<region>/region.hcl` | `aws_region`, `alb_hosted_zone_id`. |
| `_env.hcl` | Helper that resolves the current stack's env/region/project context (see below). |
| `<stack>.hcl` | Full fragment for one stack: `terraform { source }`, `dependency` blocks with mocks, `locals`, `inputs`. |
| `route53-zone.hcl` | Shared by `global/route53-{dev,test,prod,docs}`; the zone name comes from the folder name. |
| `shared/*.hcl` | Plain `locals` that **other** stacks need to read (see "Shared values"). |
| `docs/` | Helm values for the Wiki.js release (`base.yaml` + `*.yaml.tpl` templates). |
| `mock-ca.pem` | Public self-signed dummy CA (`CN=mock`, no private key) used in EKS dependency mocks. Explicitly un-ignored in `.gitignore`. |

## How to change X

| I want to… | Edit |
|---|---|
| Change a value for **one env** (sizing, a flag) | `<env>/env.hcl` – see the knob list below. |
| Change a default / module input for **all envs** | `_common/<stack>.hcl` |
| Bump a module version | `terraform { source }` in `_common/<stack>.hcl` |
| Add/change a dependency or its mock outputs | `dependency` blocks in `_common/<stack>.hcl` |
| Change the Kubernetes version | `_common/shared/eks.hcl` |
| Change the DB name / master user | `_common/shared/rds.hcl` |
| Change the Wiki.js chart version / release name | `_common/shared/docs.hcl` |
| Change the mirrored Wiki.js image tag | `_common/shared/docs.hcl` (`image_tag`), then re-run `scripts/mirror-wiki-image.sh <env>` |
| Change Wiki.js Helm values for all envs | `_common/docs/base.yaml` |
| Change per-env Wiki.js Helm values | `_common/docs/env-values.yaml.tpl` (+ a knob in `env.hcl`) |
| Change ALB / IngressClass settings | `_common/docs.hcl` + `_modules/helm-release` (IngressClassParams) |
| Change the CloudFront cache behaviours | `_common/cloudfront.hcl` (`locals`) |
| Change remote state / the provider block | `../root.hcl` |
| Add a one-off override for a single stack | `inputs = { … }` in that stack's shim (shallow-merged over the fragment's inputs) |
| Add a new stack | `scripts/new-stack.sh <stack> <module-source> [env …]` |

## Compute: EKS Auto Mode

The cluster is **EKS Auto Mode**, not managed node groups:

- AWS manages compute, autoscaling, pod/service networking, CoreDNS, EBS
  storage, load balancing and the Pod Identity agent.
- Built-in node pools are disabled. [`eks-auto-mode.hcl`](eks-auto-mode.hcl)
  creates a custom arm64 NodeClass/NodePool (Graviton) through a local Helm
  chart in `_modules/auto-mode`. The `system`/`general-purpose` built-ins
  are not used because `general-purpose` is amd64-only.
- Nodes live in **private subnets with no NAT**. All AWS API traffic goes
  through [`vpc-endpoints.hcl`](vpc-endpoints.hcl): ECR, S3, EKS, EKS Auth,
  STS, CloudWatch Logs/Metrics, Secrets Manager, EC2, ELB, ACM, Auto Scaling.
- Managed add-ons are EKS-managed (`eks-managed-addons` module): metrics-server,
  AWS Secrets Store CSI Driver provider, CloudWatch Observability. The AWS
  Load Balancer Controller, Cluster Autoscaler, VPC CNI, kube-proxy, CoreDNS
  and EFS CSI add-ons are gone because Auto Mode provides the underlying
  capabilities natively (EFS itself is no longer used).

## Env-level knobs (`<env>/env.hcl`)

Required in every env: `env`, `vpc_cidr`, `rds_instances`, `rds_scaling`, and
a `docs = { … }` map with `replica_count`, `resources_preset`, `pdb_create`.

Optional (default in brackets):

| Knob | Used by | Default |
|---|---|---|
| `is_prod` | everything via `_env.hcl` | `env == "prod"` |
| `serves_root_domain` | acm, cloudfront, docs – canonical `docs.<domain>` | `false` |
| `rds_deletion_protection` | rds | `is_prod` |
| `rds_final_snapshot` | rds | `is_prod` |
| `rds_backup_retention_period` | rds | `30` in prod, `7` otherwise |
| `rds_destroy_snapshot_hook` | rds – destroy-time `extra_arguments` | `true` |
| `cloudfront_origin_read_timeout` | cloudfront | `60` |
| `cloudfront_access_logs` | cloudfront – needs a `cloudfront-logs` stack in that env | `false` |
| `docs.admin_email` | docs – first Wiki.js root admin email | `support@<domain>` |
| `docs.hpa_enabled` | docs | `true` |
| `docs.hpa_max_replicas` | docs | `6` in prod, `2` otherwise |
| `docs.pdb_min_available` | docs | `1` |
| `docs.resource_limits` | docs – explicit requests/limits | `true` |
| `docs.helm_timeout` | docs – `null` = module default | `900` |
| `docs.admin_secret_recovery_window_in_days` | docs – `null` = module default (0) | `7` |

Inside a fragment, read optional knobs with a default so `env.hcl` only lists
real differences:

```hcl
locals {
  ctx     = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
  timeout = try(local.ctx.env_vars.cloudfront_origin_read_timeout, 60)
}
```

## `_env.hcl` exports

`read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals` returns:

| Local | Example (dev) |
|---|---|
| `env` | `dev` (`global` for `global/` stacks) |
| `region` | `us-east-1` |
| `project` / `domain` | `net-lodge104-docs` / `lodge104.net` |
| `name` | `net-lodge104-docs-dev` – canonical resource-name prefix |
| `env_domain` | `dev.docs.lodge104.net` (`null` in `global/`) |
| `docs_domain` | `dev.docs.lodge104.net`; `docs.lodge104.net` in the env with `serves_root_domain` |
| `is_prod`, `serves_root_domain` | flags, see knobs above |
| `parent_zone_id`, `alb_hosted_zone_id` | from `project.hcl` / `region.hcl` |
| `env_vars`, `region_vars`, `project_vars` | raw `locals` of `env.hcl` / `region.hcl` / `project.hcl` |
| `stack_name`, `stack_path`, `is_global` | e.g. `vpc`, `dev/us-east-1/vpc`, `false` |
| `mock_outputs_allowed_terraform_commands` | `["init", "validate", "plan", "destroy"]` |

## Wiki.js chart notes

- The chart is OCI-only: `oci://ghcr.io/requarks/charts/wiki`. The chart
  version and `appVersion` always match, so bumping `chart_version` in
  `_common/shared/docs.hcl` upgrades both chart and image.
- **Images are mirrored to ECR.** Auto Mode nodes have no internet egress,
  so `ghcr.io/requarks/wiki:<tag>` is mirrored into the private ECR
  repository (`global/ecr`) with `scripts/mirror-wiki-image.sh`. The chart's
  `image.repository` is set to the ECR URL.
- `postgresql.enabled: false` – the bundled Postgres is not used; Aurora
  PostgreSQL is configured through `externalDatabase.parameters`.
- The DB password is read from the CSI-mounted Secrets Manager file
  (`/mnt/secrets-store/rds/password`) via `DB_PASS_FILE`. We deliberately do
  not rely on the managed add-on's `secretObjects` sync.
- Aurora requires TLS (`externalDatabase.ssl.enabled: true`). Without a CA
  secret, the chart uses the container's system roots and full hostname
  verification.
- The Wiki.js chart has no HPA; `_modules/helm-release` creates the
  `HorizontalPodAutoscaler` when `hpa_enabled` is true.
- `persistence` is off: `/wiki/data` is a per-replica cache. Auto Mode nodes
  are replaced every ~14 days, so no persistent volume is used.
- Behind the ALB/CloudFront, enable **Administration → Security → Trust
  Proxy** after first login so client IPs are recorded correctly.

## Gotchas (Terragrunt v1.1.6)

- **Use `include` for fragments, `read_terragrunt_config` for helpers.** In a
  file loaded with `read_terragrunt_config()`, `find_in_parent_folders()` and
  `get_terragrunt_dir()` resolve from `_common/`, not from the stack. That's
  why `_env.hcl` walks up from `get_original_terragrunt_dir()`.
  `scripts/verify-env-helper.sh` checks this.
- **`include` is single-level.** A fragment can't `include` another file;
  read helpers with `read_terragrunt_config()` instead.
- **Fragments with `dependency` blocks can't be read from another stack.**
  `read_terragrunt_config()` tries to resolve the dependencies relative to
  the reader and fails. Put values other stacks need in `shared/<x>.hcl`.
- **`locals` are evaluated before dependencies.** Anything that uses
  `dependency.*.outputs` has to be written in `inputs` (or `generate`), not
  in `locals`.
- **Relative `config_path` resolves from the stack.** `config_path = "../vpc"`
  in a fragment points at the sibling stack of whichever env includes it.
- **No `dynamic` blocks inside `terraform {}`.** To switch an
  `extra_arguments` block off, set `commands = []` (see `rds.hcl`).
- **`null` inputs are passed through explicitly.** To fall back to a module
  default, leave the key out with a conditional `merge()` instead of setting
  it to `null` (see `docs.hcl`).
- **Optional dependencies:** `dependency { enabled = false }` keeps the
  dependency out of the run graph and resolves to its mocks.
- **Helm `values` lists are merged like repeated `-f` files.** For any
  top-level key, the last block that sets it wins wholesale; nested maps are
  replaced wholesale too, not deep-merged. Keep every entry for a key (e.g.
  `volumes`, `externalDatabase`) in the same template -- a later block that
  only sets `externalDatabase.parameters` would reset
  `externalDatabase.ssl.enabled` to the chart default.
- **Auto Mode has no `kubernetes_manifest` CRDs at plan time.** Custom
  resources (NodeClass/NodePool, IngressClassParams) are installed with
  `helm_release` so a fresh `run --all` works without pre-installing CRDs.

## Checking a change is a no-op

```bash
scripts/render-snapshot.sh /tmp/before        # on the base branch
# ...make the change...
scripts/render-snapshot.sh /tmp/after
diff -r /tmp/before /tmp/after                 # empty diff == same config
scripts/lint-shims.sh                          # shims stay thin
terragrunt hcl fmt --check
```

`render-snapshot.sh` renders every stack offline (dependency outputs are not
fetched, so no AWS access is needed) and masks render-time timestamps. Finish
with a read-only `terragrunt plan -lock=false` on the affected test/prod
stacks.
