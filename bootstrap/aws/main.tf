# One-off AWS bootstrap for the harness. Run this ONCE, from your codespace (or
# your own machine), with administrator credentials for the AWS account you want
# to use (see "Set up AWS" in the top-level README):
#
#   cd bootstrap/aws
#   terraform init
#   terraform apply -var="github_owner=<owner from the repo URL>" -var="github_repo=<repo name from the URL>" -var="github_sub_prefix=<see README>" -var="state_bucket_name=<globally-unique-name>"
#
# It creates:
#   - the GitHub Actions OIDC identity provider (skip with create_oidc_provider=false if your account already has one)
#   - an S3 bucket for Terraform state (versioned, encrypted, private)
#   - three IAM roles the workflows assume through OIDC (no long-lived AWS keys):
#       read-only        -> workflow 2 (speculative plan + Security Agent), pull_request events only
#       staging deployer -> workflow 3, jobs running in the "staging" GitHub environment only
#       prod deployer    -> workflow 3, jobs running in the "production" GitHub environment only
#
# This bootstrap keeps its own state locally (terraform.tfstate in this
# folder). Keep that file safe, or move it to a backend of your choice.

terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "terraform-bootstrap"
    }
  }
}

data "aws_caller_identity" "current" {}

# sub_prefix is the start of every OIDC subject GitHub issues for this
# repository: either the immutable form (with numeric IDs) or the older
# repo:OWNER/REPO form.
locals {
  repo         = "${var.github_owner}/${var.github_repo}"
  sub_prefix   = var.github_sub_prefix != "" ? var.github_sub_prefix : "repo:${local.repo}"
  oidc_host    = "token.actions.githubusercontent.com"
  oidc_arn     = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : "arn:aws:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/${local.oidc_host}"
  state_bucket = aws_s3_bucket.state.arn
}

# ---------- GitHub OIDC provider ----------

resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url            = "https://${local.oidc_host}"
  client_id_list = ["sts.amazonaws.com"]
}

# ---------- Terraform state bucket ----------

resource "aws_s3_bucket" "state" {
  # checkov:skip=CKV_AWS_18:Access logging needs a second bucket; add one for production use
  # checkov:skip=CKV_AWS_144:Cross-region replication is out of scope for the demo
  # checkov:skip=CKV2_AWS_62:No event notifications are needed for a state bucket
  # checkov:skip=CKV_AWS_145:SSE-S3 (AES256) is enough for the demo; switch to a KMS key if your policy requires it
  bucket = var.state_bucket_name
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

data "aws_iam_policy_document" "state_tls_only" {
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.state.arn, "${aws_s3_bucket.state.arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id
  policy = data.aws_iam_policy_document.state_tls_only.json
}
