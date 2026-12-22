# Provider and backend setup.
#
# The S3 backend is configured at `terraform init` time with -backend-config
# flags (bucket, key, region), so the same code can serve staging and
# production. See the top-level README for the values each workflow passes.

terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    encrypt      = true
    use_lockfile = true # S3-native state locking (Terraform 1.10+), no DynamoDB table needed
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.common_tags
  }
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = var.repository
    },
    var.extra_tags,
  )
}
