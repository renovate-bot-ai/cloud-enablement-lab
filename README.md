# Cloud Enablement Lab

Isolated reproduction of a CI/CD privilege pattern common to
Terraform-based GCP project-vending repositories.

> Research lab. Every resource lives in a disposable sandbox GCP project.
> No production code, credentials, or customer data are present.

## The pattern

A repository owns many Terraform project roots under `projects/`. Pull
requests are planned automatically by Cloud Build:

1. `tactical/global_terraform_pipeline.yaml` discovers changed directories
   under `projects/` that contain `versions.tf`.
2. It runs `terraform init`, `terraform validate`, and `terraform plan` in
   each discovered root.
3. The plan executes as the Cloud Build build identity. There is no
   read-only plan service account and no static policy check before
   `terraform init`.

`terraform init` and `terraform plan` consume configuration from the pull
request. Providers and data sources are code, so plan-time execution
happens with the build identity's credentials.

## Chain and status

| Link | Claim | Status |
| ---- | ----- | ------ |
| 1 | `projects/**` is unrestricted while `tactical/`, `factory/`, `scripts/` are push-restricted | Emulated locally (`lab/verify_push_restrictions.sh`); GitHub push rules are not available to this account (see `rulesets/README.md`) |
| 2 | Unreviewed PR content reaches CI without approval for write-access collaborators | Executed (owner path): owner-authored PR #3 fired build `b2768d25...` with no `/gcbrun`; external-contributor path documented |
| 3 | `terraform plan` executes attacker configuration as the live build identity | Executed via a plan-time `external` data source on branch `research/link3-plan-rce` |
| 4 | The build identity is deny-policy exempt while a peer is blocked | Not executable without a GCP organization (deny-policy administration is org-scoped); exact policy recorded in `rulesets/deny-policy.example.json` |
| 5 | Unreviewed `projects/**` content performs a privileged write | Executed: the plan-time program creates a firewall rule as the build identity |

## Layout

```
tactical/global_terraform_pipeline.yaml   pipeline definition (write-restricted)
scripts/plan_changed.sh                   init/validate/plan loop (write-restricted)
factory/                                  project-factory module source (write-restricted)
projects/poc/                             project root (UNRESTRICTED)
projects/example-prod/                    enumeration sample (UNRESTRICTED)
rulesets/                                 ruleset definitions + availability notes
lab/                                      local verification harnesses
docs/                                     findings
```

## Rulesets

- `push-file-restrictions` (target `push`, enforcement `active`, no bypass
  actors) restricts `tactical/*`, `tactical/**/*`, `factory/*`,
  `factory/**/*`, `scripts/*`, `scripts/**/*`.
- `protect-default` (target `branch`) applies only to `~DEFAULT_BRANCH`; it
  does not cover feature branches.

GitHub currently only allows push rules on organization-owned,
non-public repositories, so the native push rule cannot be created on
this account. The path-matching behavior is reproduced by
`lab/verify_push_restrictions.sh`.

## Safety

- Never run this against a real organization.
- Tear down the sandbox project when the research run is finished.
