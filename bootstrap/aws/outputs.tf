# Copy these into your repository's Actions variables (see the top-level README).

output "AWS_REGION" {
  description = "Repository variable AWS_REGION"
  value       = var.aws_region
}

output "TF_STATE_BUCKET" {
  description = "Repository variable TF_STATE_BUCKET"
  value       = aws_s3_bucket.state.bucket
}

output "AWS_READONLY_ROLE_ARN" {
  description = "Repository variable AWS_READONLY_ROLE_ARN"
  value       = aws_iam_role.readonly.arn
}

output "AWS_STAGING_DEPLOYER_ROLE_ARN" {
  description = "Repository variable AWS_STAGING_DEPLOYER_ROLE_ARN"
  value       = aws_iam_role.staging_deployer.arn
}

output "AWS_PROD_DEPLOYER_ROLE_ARN" {
  description = "Repository variable AWS_PROD_DEPLOYER_ROLE_ARN"
  value       = aws_iam_role.prod_deployer.arn
}
