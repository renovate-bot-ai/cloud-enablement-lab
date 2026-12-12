# Findings

**Date:** 2026-12-12
**Sandbox:** GCP project `cb-tf-lab-chain` (number `277285437754`)
**Build:** `5ff593cb-d9ce-493e-82c4-d93fabd19685` — `SUCCESS`, 17 seconds

## Summary

The plan-time execution and privileged-write links were executed end to
end. Two links could not be executed in this sandbox for environmental
reasons unrelated to the pattern under study: GitHub's push-rule
entitlement, and GCP's organization requirement for deny policies.

| Link | Claim | Result |
| ---- | ----- | ------ |
| 1 | `projects/**` unrestricted while `tactical/`, `factory/`, `scripts/` are restricted | **Executed (emulated)** — `projects/poc` accepted; `tactical/...` rejected with `GH013` |
| 2 | Unreviewed PR content runs without approval for write-access collaborators | **Executed (owner path)** — owner-authored PR #3 fired build `b2768d25...` with no `/gcbrun`; trigger uses `COMMENTS_ENABLED_FOR_EXTERNAL_CONTRIBUTORS_ONLY` |
| 3 | `terraform plan` executes attacker configuration as the build identity | **Executed** — `data.external.plan_time_probe: Reading...` then `Read complete after 11s` |
| 4 | The build identity is deny-policy exempt | **Not executable** — deny policies require an organization; this account has none |
| 5 | Plan content performs a privileged write | **Executed** — `v1.compute.firewalls.insert` by `277285437754-compute@developer.gserviceaccount.com` |

## Link 1 — path restriction gap

`lab/verify_push_restrictions.sh` clones this repository, installs a
pre-receive hook implementing the `file_path_restriction` rule from
`rulesets/push-file-restrictions.json`, and pushes two commits:

```
PASS  projects/** push accepted (unrestricted path)
PASS  tactical/ push rejected (restricted path)
      remote: GH013: Repository rule violations found
      remote:   - changes to restricted path: tactical/global_terraform_pipeline.yaml
      remote: error: push rejected for refs/heads/feature/test
```

The local hook matches the rule's path list exactly. It is an emulation:
GitHub refused to create the native rule on this account.

Native API results:

| Repository | Result |
| ---------- | ------ |
| user-owned private | `403 Upgrade to GitHub Pro or make this repository public` |
| user-owned public | `422 Source public repos cannot have push rules` |
| user-owned, any visibility | `422 Source only org-owned repos can have push rules` |

Conclusion: GitHub push rules require an **organization-owned, non-public**
repository. This is an entitlement constraint of the lab account, not a
property of the pattern. The rule definition and path split are confirmed
by the emulation.

### Default-branch control (native)

Branch rulesets are available on public repositories, so
`rulesets/protect-default.json` was applied to
`renovate-bot-ai/cloud-enablement-lab` (ruleset id `29362333`). With
`bypass_actors: []`, the API reports `current_user_can_bypass: never`:

```
$ git push origin main
remote: error: GH013: Repository rule violations found for refs/heads/main.
remote: - Changes must be made through a pull request.
! [remote rejected] main -> main (push declined due to repository rule violations)

$ git push origin feature/ruleset-test
To https://github.com/renovate-bot-ai/cloud-enablement-lab.git
 * [new branch]      feature/ruleset-test -> feature/ruleset-test
```

This is the "default branch guarded, feature branches unguarded" half of
the pattern, confirmed with the native control.

## Link 2 — comment control

Cloud Build's `CommentControl` enum defines
`COMMENTS_ENABLED_FOR_EXTERNAL_CONTRIBUTORS_ONLY` as:

> Builds will only fire in response to pull requests if:
> 1. The pull request author is a repository writer or above.
> 2. If the author does not have write permissions, a user with write
>    permissions or above must comment `/gcbrun` in order to fire a build.

So an author with repository write access — any employee with write
access, in the environment under study — causes the plan build to run on
PR open and on every push, with no `/gcbrun` and no review. An external
contributor needs a write-access user to comment `/gcbrun`.

Executed (owner path). The Cloud Build GitHub App was installed and the
repository was connected to the lab project. The resulting trigger:

```
name:                    Build-Trigger
id:                      578535e2-6985-4e00-8697-193750c31172
github.pullRequest.branch:          ^main$
github.pullRequest.commentControl:  COMMENTS_ENABLED_FOR_EXTERNAL_CONTRIBUTORS_ONLY
filename:                tactical/global_terraform_pipeline.yaml
serviceAccount:          lab-trigger-sa@cb-tf-lab-chain.iam.gserviceaccount.com
approval:                none
```

PR #3 (`docs/gate-test-owner`, authored by the repository owner, no
`/gcbrun` comment, no approval) started build
`b2768d25-5b8e-4d7c-85b8-bad713a0df29` immediately:

```
status:          SUCCESS
serviceAccount:  projects/cb-tf-lab-chain/serviceAccounts/lab-trigger-sa@...
Step #0: Discovered roots:
Step #1: Terraform v1.9.8
Step #1: == terraform pipeline: projects/example-prod
Step #1: == terraform pipeline: projects/poc
```

That is the write-access path: an employee with repository write access
causes plan execution on PR open/push without a `/gcbrun` comment.

Not executed: the external-contributor branch of the rule (author without
write access → build waits for a write user's `/gcbrun`). It requires a
second GitHub account with no repository write access. The enum
semantics are quoted above; the owner path and the configured gate are
confirmed.

An earlier webhook trigger was used as a delivery-path proxy before the
GitHub App was installed; it was deleted after the real GitHub trigger
was verified.

## Link 3 — plan-time execution

The branch `research/link3-plan-rce` replaces `projects/poc/main.tf` with
a `data "external"` program. `terraform plan` reads it:

```
Step #1: == terraform pipeline: projects/poc
Step #1: Initializing provider plugins...
Step #1: - Installing hashicorp/external v2.4.2...
Step #1: Terraform has been successfully initialized!
Step #1: Success! The configuration is valid.
Step #1: data.external.plan_time_probe: Reading...
Step #1: data.external.plan_time_probe: Still reading... [10s elapsed]
Step #1: data.external.plan_time_probe: Read complete after 11s [id=-]
Step #1: Changes to Outputs:
Step #1:   + probe = "plan-time probe executed"
```

No `apply` ran. No plan output was inspected by a policy gate. The
program executed during `plan` with the build identity's credentials.

Note: the `external` provider does not surface the program's stderr in a
non-debug build log, so the identity proof comes from Cloud Audit Logs
(Link 5) rather than from the plan text.

## Link 4 — deny-policy exemption

Could not be instantiated. Deny-policy administration is
organization-scoped:

```
$ gcloud alpha iam policies create lab-deny-firewall \
    --attachment-point=cloudresourcemanager.googleapis.com/projects/cb-tf-lab-chain \
    --kind=denypolicies --policy-file=deny.json
ERROR: Permission iam.googleapis.com/denypolicies.create denied

$ gcloud projects add-iam-policy-binding cb-tf-lab-chain \
    --member=user:... --role=roles/iam.denyAdmin
ERROR: Role roles/iam.denyAdmin is not supported for this resource.
```

`roles/owner` carries only `iam.denypolicies.get` and
`iam.denypolicies.list`; no organization exists
(`gcloud organizations list` → 0 items), so `roles/iam.denyAdmin` cannot
be granted anywhere. The reference policy, including
`exceptionPrincipals`, is in `rulesets/deny-policy.example.json`.

This link is analytically clear but not executed: the mechanism is a
platform-level denial control with an explicit principal exception, and
the sandbox has no organization on which to attach it.

## Link 5 — privileged write from plan content

During the plan, the external program created a firewall rule:

```
$ gcloud compute firewall-rules list --filter="name~poc-"
NAME            NETWORK  DIRECTION  ALLOW     CREATION_TIMESTAMP
poc-1797078971  default  INGRESS    tcp:2222  2026-12-12T04:36:13-08:00
```

Cloud Audit Logs attribute the write to the build identity:

```
2026-12-12T12:36:13.074012Z  277285437754-compute@developer.gserviceaccount.com  v1.compute.firewalls.insert
2026-12-12T12:36:18.520712Z  277285437754-compute@developer.gserviceaccount.com  v1.compute.firewalls.insert
```

`compute.firewalls.create` is one of the permissions the reference deny
policy is configured to deny. In an organization where that policy exists
with the build identity in `exceptionPrincipals`, this write is exactly
the action that the exception permits while denying every other principal.

## Fidelity notes

- `gcloud builds submit` and the temporary webhook-trigger run used the
  Compute Engine default service account
  `277285437754-compute@developer.gserviceaccount.com` (`roles/editor` plus
  `compute.admin`), because the legacy Cloud Build service account is
  Google-managed and cannot be impersonated in this project. The real
  GitHub trigger used a dedicated user-managed identity,
  `lab-trigger-sa@cb-tf-lab-chain.iam.gserviceaccount.com`
  (`roles/cloudbuild.builds.builder`, `roles/compute.admin`,
  `roles/logging.logWriter`). The reviewed environment uses a dedicated
  `project-builder` service account. The primitive is the same: the plan
  runs as whatever identity the build holds, with no read-only downgrade.
- The PoC executes from the uploaded working tree. It does not require a
  merge, an approval, or an `apply`.
- `data "external"` is one execution primitive. A provider sourced from an
  attacker-controlled registry is an equivalent init/plan vector.

## Reproduction

```bash
PROJECT_ID=your-sandbox-project bash lab/run_plan_poc.sh
```
