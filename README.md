# docs.lodge104.net

Infrastructure as code for the **Lodge 104 documentation wiki**
([docs.lodge104.net](https://docs.lodge104.net)) on AWS, managed with
[Terragrunt](https://terragrunt.gruntwork.io/) and Terraform.

Each environment is a full, isolated stack: [Wiki.js](https://js.wiki/) 3.x
(official `requarks/charts/wiki` Helm chart) on **EKS Auto Mode**, Aurora
PostgreSQL Serverless v2 and a WAF-protected CloudFront distribution in
front of the ALB.

## Architecture

```mermaid
flowchart LR
    user([Visitor]) --> r53[Route 53]
    r53 --> cf[CloudFront + WAF]
    cf -->|HTTPS origin| alb[ALB<br/>CloudFront-only SG]
    subgraph vpc [VPC]
        alb --> wiki[Wiki.js pods<br/>EKS Auto Mode · Graviton]
        wiki --> rds[(Aurora PostgreSQL<br/>Serverless v2)]
    end
    wiki -. SMTP .-> ses[SES]
```

- **Edge:** CloudFront terminates TLS (ACM), applies the WAF and the
  Wiki.js cache behaviours, and serves branded 502/503/403 pages. The ALB only
  accepts traffic from CloudFront's origin-facing IP ranges.
- **Compute:** EKS Auto Mode — AWS manages compute, autoscaling, pod/service
  networking, CoreDNS, EBS storage and load balancing. A custom arm64
  NodeClass/NodePool runs the workloads on Graviton; Auto Mode replaces
  nodes roughly every 14 days. No EC2 nodes, ASGs or bastion to manage.
- **Data:** Aurora PostgreSQL Serverless v2 with credentials in Secrets
  Manager, mounted into pods through the Secrets Store CSI driver. Wiki.js
  stores all content in the database.
- **Egress:** private subnets with **no NAT**. The EKS cluster is **IPv6**; pods reach IPv6-enabled internet hosts (e.g. the OIDC provider) via an egress-only internet gateway, IPv4-only hosts are unreachable. Nodes and controllers reach
  AWS services through VPC endpoints; container images come from a private
  ECR mirror of the Wiki.js image.
- **Observability:** CloudWatch Omni (OTLP via a CloudWatch Agent
  collector, Wiki.js instrumented with ADOT), WAF logs and CloudFront access
  logs (prod).

## Environments

| Env | Hostname | Notes |
|---|---|---|
| `prod` | `docs.lodge104.net` | On-demand + spot nodes, HPA up to 6, deletion protection, 30-day backups |
| `test` | `test.docs.lodge104.net` | Production-like, smaller |
| `dev` | `dev.docs.lodge104.net` | Spot nodes, no HPA/PDB, cheapest settings |

All envs run in `us-east-1`. DNS is delegated as
`lodge104.net → docs.lodge104.net → {dev,test}.docs.lodge104.net`. Prod
serves `docs.lodge104.net` directly from the shared zone (no separate prod
zone); dev/test have their own delegated zones. Account-wide pieces (DNS
zones and the shared ECR repository) live in `global/`.

## Repository layout

```text
root.hcl              Remote state (S3, one key per stack) + generated AWS provider
project.hcl           Project constants (name, domain, parent zone)
_common/              ALL stack logic: one <stack>.hcl fragment per stack
  _env.hcl            Resolves env/region/project context for any stack
  shared/             Values other stacks need (k8s version, DB name, chart)
  docs/               Wiki.js Helm values (base.yaml + per-env templates)
  README.md           Detailed guide: "to change X, edit Y", env knobs, gotchas
_modules/             Local Terraform modules (auto-mode, ecr-repository,
                      helm-release, vpc-endpoints, ...)
dev/ test/ prod/
  env.hcl             Env-level knobs (sizing, flags) – only what differs
  us-east-1/
    region.hcl
    <stack>/terragrunt.hcl   10-line shim: include root + include _common/<stack>.hcl
global/<stack>/terragrunt.hcl  Account-wide stacks, same shim pattern
scripts/              Scaffolding, linting, image mirroring and no-op checks
```

Every `terragrunt.hcl` under `dev/`, `test/`, `prod/` and `global/` is a
**thin shim**:

```hcl
include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/_common/vpc.hcl"
}

inputs = {}
```

So a routine change is one edit in `_common/` (applies to every env) or in an
env's `env.hcl` (one env only). See **[`_common/README.md`](_common/README.md)**
for where each setting lives and the full list of env knobs.

## Getting started

### Prerequisites

The [dev container](.devcontainer/devcontainer.json) (GitHub Codespaces or VS
Code) has everything installed. To work locally you need:

- Terragrunt **v1.1.x** (CI pins 1.1.6) and Terraform **≥ 1.9**
- AWS CLI v2, with credentials for the project account (AWS IAM Identity
  Center / SSO)
- `kubectl`, `helm` and `docker` (buildx) for mirroring the Wiki.js image
- Optional: [`pre-commit`](https://pre-commit.com/) and `jq`

### Bootstrap order for a new account

1. Create the state bucket / bootstrap Terragrunt.
2. Apply `global/ecr`, then mirror the Wiki.js image:
   ```bash
   scripts/mirror-wiki-image.sh prod us-east-1
   ```
3. Apply `global/route53-docs` (and `global/route53-parent` for the
   delegation) before the env zones.
4. Apply each environment (`vpc`, `vpc-endpoints`, `eks`, `eks-auto-mode`,
   `eks-addons`, `rds`, `docs`, ...). `terragrunt run --all apply` handles the
   dependency order.

### Plan and apply a stack

```bash
aws sso login                              # or export credentials
cd test/us-east-1/docs
terragrunt plan
terragrunt apply
```

Run every stack in an environment, in dependency order:

```bash
cd test
terragrunt run --all plan
```

To tear the whole environment down, use `terragrunt run --all destroy` rather
than destroying stacks in arbitrary order. In particular, `docs` must be
destroyed before `eks-addons`: the `wiki-infra` Helm release contains a
`SecretProviderClass`, and Helm cannot build its delete plan after the Secrets
Store CSI Driver add-on has removed that CRD. This ordering is encoded in
`_common/docs.hcl`.

State lives in `s3://net-lodge104-docs-terraform-state/<stack path>/terraform.tfstate`
with S3-native locking. For read-only checks use `terragrunt plan -lock=false`.

> **Promote changes `dev → test → prod`.** A change in `_common/` affects
> every environment at once; plan it in each env before applying to prod.

### Connect to a cluster

```bash
aws eks update-kubeconfig --name net-lodge104-docs-<env> --region us-east-1 --alias <env>
kubectl --context <env> -n wiki get pods
```

### First login

The Wiki.js admin email/password are generated at apply time and stored in
Secrets Manager (`net-lodge104-docs-<env>-wiki-admin-credentials`). Unless
`admin_email` is set in `env.hcl`, the email is `support@lodge104.net`.

After the first login, enable **Administration → Security → Trust Proxy** so
the wiki records the visitor's address (CloudFront/ALB are proxy hops).

## Common tasks

| Task | How |
|---|---|
| Resize an environment (DB ACUs, Wiki.js replicas) | Edit `<env>/env.hcl` |
| Change a setting for all environments | Edit `_common/<stack>.hcl` |
| Bump a module or chart version | `terraform { source }` in `_common/<stack>.hcl`, or `_common/shared/*.hcl` |
| Mirror a new Wiki.js image | `scripts/mirror-wiki-image.sh <env> [region]` |
| Add a new stack | `scripts/new-stack.sh <stack> <module-source> [dev test prod \| global]` |
| Prove a refactor is a no-op | `scripts/render-snapshot.sh /tmp/before` → change → `scripts/render-snapshot.sh /tmp/after` → `diff -r` |
| Reset a Wiki.js admin password | `kubectl exec -it deploy/wiki -n wiki -- backend/cli.ts reset-password` |

## Quality checks

| Check | Command | Runs in |
|---|---|---|
| HCL formatting | `terragrunt hcl fmt --check` | CI, pre-commit |
| Thin-shim lint | `scripts/lint-shims.sh` | CI, pre-commit |
| Offline render of all stacks | `scripts/render-snapshot.sh <dir>` | CI |
| Wiki.js chart values | `helm template` over the rendered `inputs.values` | manual |
| `_env.hcl` resolution | `scripts/verify-env-helper.sh` | manual |
| Terraform fmt / module docs | `terraform fmt`, `terraform-docs` | pre-commit |
| Security scan | tfsec | CI (`prod`) |
| Lint (MegaLinter) | – | CI (PRs to `prod`) |

```bash
pre-commit install          # run the checks on every commit
pre-commit run --all-files
```

## Further reading

- [`_common/README.md`](_common/README.md) – configuration guide, env knobs,
  Terragrunt gotchas
- [`_modules/`](_modules) – module READMEs (auto-mode, ecr-repository,
  helm-release, vpc-endpoints, ses-smtp-user, s3-storage)

## License

Released into the public domain under [The Unlicense](LICENSE).
