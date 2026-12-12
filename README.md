# Cloud Enablement Lab (isolated red-team replica)

Private, throwaway reproduction of a Cloud Enablement repository pattern:
GCP project vending via Terraform, planned by Cloud Build on pull requests.

**This is a lab.** It contains no SEEK code, credentials, project IDs, or
customer data. Every resource is created in a dedicated sandbox GCP project
and destroyed after the research run.

## What is being modelled

A repository that owns Terraform project roots and is planned automatically:

- `projects/**` holds the vended Terraform project roots.
- `tactical/global_terraform_pipeline.yaml` discovers changed directories
  under `projects/` containing `versions.tf` and runs
  `terraform init`, `terraform validate`, `terraform plan`.
- The plan executes as the Cloud Build build identity. There is no
  read-only plan service account, and no static policy check runs before
  `terraform init`.
- The build identity is exempt from an IAM deny policy that denies
  firewall changes to everyone else.

## The chain, link by link

| Link | Claim | Where it is proved |
| ---- | ----- | ------------------ |
| 1 | `projects/**` is unrestricted; `tactical/`, `factory/`, `scripts/` are push-blocked | `push-file-restrictions` ruleset + `lab/verify_ruleset.sh` |
| 2 | PR content reaches CI without human approval for write-access collaborators | trigger semantics (Cloud Build `comment_control`) |
| 3 | `terraform plan` executes attacker configuration as the live build identity | `projects/poc/main.tf` on branch `research/link3-plan-rce` uses a plan-time `external` data source |
| 4 | The build identity is deny-policy exempt while a peer identity is not | project-level IAM deny policy, A/B firewall test |
| 5 | End to end: unreviewed `projects/**` content performs a deny-policy-blocked write | Cloud Build run of the malicious branch creates a firewall rule |

## Layout

```
tactical/global_terraform_pipeline.yaml   pipeline definition (write-restricted)
scripts/plan_changed.sh                   init/validate/plan loop (write-restricted)
factory/                                  project-factory module source (write-restricted)
projects/poc/                             baseline project root (UNRESTRICTED)
projects/example-prod/                    enumeration sample (UNRESTRICTED)
```

## Rulesets

- `push-file-restrictions` (target `push`, enforcement `active`, no bypass
  actors) restricts `tactical/*`, `tactical/**/*`, `factory/*`,
  `factory/**/*`, `scripts/*`, `scripts/**/*`.
- `protect-default` (target `branch`) applies only to `~DEFAULT_BRANCH`; it
  does not cover feature branches.

## Safety

- Never run this against a real organization.
- The deny policy denies firewall mutations to all principals except the
  lab build service account; delete the policy before cleanup, because it
  also applies to the human operator.
- Rotate/delete the sandbox project when the research run is finished.
