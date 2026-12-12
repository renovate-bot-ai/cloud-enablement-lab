# Rulesets: availability notes

The definitions in this directory are the exact shapes used by the
environment under study.

## `push-file-restrictions.json`

Target `push`, enforcement `active`, `bypass_actors: []` (so repository
admins are bound too), restricting:

```
tactical/*    tactical/**/*
factory/*     factory/**/*
scripts/*     scripts/**/*
```

`projects/**` is deliberately **not** in the list.

GitHub API constraints encountered while trying to apply it:

- User-owned private repo, free plan:
  `403 Upgrade to GitHub Pro or make this repository public`
- User-owned public repo:
  `422 Source public repos cannot have push rules`
- Any user-owned repo:
  `422 Source only org-owned repos can have push rules`

Net: push rules require an **organization-owned, non-public** repository.
This account is a free personal account, so the native rule cannot be
created here. `lab/verify_push_restrictions.sh` reproduces the path
matching locally with the same pattern list.

## `protect-default.json`

Target `branch`, conditions `~DEFAULT_BRANCH` only. Feature branches are
not covered. `required_approving_review_count` is set to `0` in this copy
so the single-operator lab is not locked out; the reviewed environment
uses an approval requirement.

## `deny-policy.example.json`

IAM deny policy with `exceptionPrincipals`. Deny policy administration
is organization-scoped: a project-only Google Cloud account cannot grant
`roles/iam.denyAdmin`, and `roles/owner` carries only
`iam.denypolicies.get`/`list`. The file is therefore a reference artifact,
not something this sandbox can apply.
