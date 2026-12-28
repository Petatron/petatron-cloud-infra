variable "alert_email" {
  description = "Address that receives budget alerts. Pass it on the command line; do not commit it."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly spend that triggers a budget alert."
  type        = number
  default     = 10
}

# GitHub's immutable subject format: names alone could be reused by someone else
# after a rename or deletion, the IDs cannot. Read them with:
#   gh api repos/Petatron/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix
variable "infra_repo_subject" {
  description = "OIDC subject prefix of the repository that runs Terraform."
  type        = string
  default     = "repo:Petatron@123859887/petatron-cloud-infra@1514630885"
}

variable "apply_environment" {
  description = "GitHub environment, with a required reviewer, that may apply changes."
  type        = string
  default     = "aws-infra"
}
