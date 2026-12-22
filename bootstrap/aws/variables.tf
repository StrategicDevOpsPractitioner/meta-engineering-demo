variable "github_owner" {
  description = "The GitHub organisation or user account that owns your copy of the repository, exactly as it appears in the repository URL (case-sensitive). For https://github.com/StrategicDevOpsPractitioner/meta-engineering-demo it is StrategicDevOpsPractitioner. Not your own name, unless the repository lives in your personal account, in which case it is your GitHub username."
  type        = string
}

variable "github_repo" {
  description = "The repository name, exactly as it appears in the repository URL, without the owner. For https://github.com/StrategicDevOpsPractitioner/meta-engineering-demo it is meta-engineering-demo."
  type        = string
}

variable "github_sub_prefix" {
  description = "The OIDC subject prefix GitHub uses for your repository. Repositories created after 15 July 2026 use GitHub's immutable subject format (for example repo:YOUR-GITHUB-OWNER@123456789/YOUR-REPO-NAME@987654321), which includes two numeric IDs, one for the owner and one for the repository. It is one value: paste the whole line exactly as printed. It does not replace github_owner or github_repo. Get yours with: gh api repos/OWNER/REPO/actions/oidc/customization/sub --jq .sub_claim_prefix. Leave empty to use the older repo:OWNER/REPO format."
  type        = string
  default     = ""

  validation {
    condition     = var.github_sub_prefix == "" || (startswith(var.github_sub_prefix, "repo:") && !endswith(var.github_sub_prefix, ":"))
    error_message = "github_sub_prefix must start with \"repo:\" and must not end with \":\". Paste the sub_claim_prefix value exactly as the gh api command prints it."
  }
}

variable "aws_region" {
  description = "Region for the state bucket. Use the same value as the AWS_REGION repository variable."
  type        = string
  default     = "us-east-1"
}

variable "state_bucket_name" {
  description = "Globally unique name for the Terraform state bucket."
  type        = string
}

variable "project_name" {
  description = "Must match project_name in terraform/variables.tf. Scopes the IAM permissions for the flow-log role."
  type        = string
  default     = "sdp-harness"
}

variable "create_oidc_provider" {
  description = "Set to false if your AWS account already has the token.actions.githubusercontent.com OIDC provider."
  type        = bool
  default     = true
}
