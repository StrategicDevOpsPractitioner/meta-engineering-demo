# IAM roles assumed by the workflows through GitHub OIDC.

# Trust policy builder: only this repository, only the given OIDC subject.
data "aws_iam_policy_document" "trust" {
  for_each = {
    readonly = "${local.sub_prefix}:pull_request"
    staging  = "${local.sub_prefix}:environment:staging"
    prod     = "${local.sub_prefix}:environment:production"
  }

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [local.oidc_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = [each.value]
    }
  }
}

# ---------- Read-only: speculative plan + Security Agent ----------

data "aws_iam_policy_document" "readonly" {
  # checkov:skip=CKV_AWS_356:Describe/List/Get calls on these services do not support resource-level restrictions
  statement {
    sid = "ReadNetworkAndRelatedResources"
    actions = [
      "ec2:Describe*",
      "kms:DescribeKey",
      "kms:GetKeyPolicy",
      "kms:GetKeyRotationStatus",
      "kms:ListAliases",
      "kms:ListResourceTags",
      "logs:DescribeLogGroups",
      "logs:ListTagsForResource",
      "logs:ListTagsLogGroup",
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "sts:GetCallerIdentity",
    ]
    resources = ["*"]
  }

  statement {
    sid       = "ReadTerraformState"
    actions   = ["s3:ListBucket"]
    resources = [local.state_bucket]
  }

  statement {
    sid       = "ReadTerraformStateObjects"
    actions   = ["s3:GetObject"]
    resources = ["${local.state_bucket}/network/*"]
  }
}

resource "aws_iam_role" "readonly" {
  name                 = "GitHubActions-AWSNetworkReadOnlyAccess"
  assume_role_policy   = data.aws_iam_policy_document.trust["readonly"].json
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "readonly" {
  name   = "network-read-only"
  role   = aws_iam_role.readonly.id
  policy = data.aws_iam_policy_document.readonly.json
}

# ---------- Deployers: staging and production ----------

data "aws_iam_policy_document" "deployer" {
  for_each = toset(["staging", "prod"])

  # checkov:skip=CKV_AWS_355:VPC, subnet and security group actions need "*" because the IDs are not known in advance
  # checkov:skip=CKV_AWS_290:Write access is scoped by service and, for IAM, by role name prefix
  # checkov:skip=CKV_AWS_111:Write access is scoped by service and, for IAM, by role name prefix
  # checkov:skip=CKV_AWS_109:KMS key policy management is needed to create the flow-log key
  # checkov:skip=CKV_AWS_356:See CKV_AWS_355
  statement {
    sid = "ManageNetwork"
    actions = [
      "ec2:*Vpc*",
      "ec2:*Subnet*",
      "ec2:*Route*",
      "ec2:*InternetGateway*",
      "ec2:*SecurityGroup*",
      "ec2:*FlowLogs*",
      "ec2:*Tags",
      "ec2:Describe*",
    ]
    resources = ["*"]
  }

  statement {
    sid = "ManageFlowLogEncryptionAndLogs"
    actions = [
      "kms:CreateKey",
      "kms:DescribeKey",
      "kms:EnableKeyRotation",
      "kms:GetKeyPolicy",
      "kms:GetKeyRotationStatus",
      "kms:ListResourceTags",
      "kms:PutKeyPolicy",
      "kms:ScheduleKeyDeletion",
      "kms:TagResource",
      "kms:UntagResource",
      "logs:CreateLogGroup",
      "logs:DeleteLogGroup",
      "logs:DescribeLogGroups",
      "logs:PutRetentionPolicy",
      "logs:AssociateKmsKey",
      "logs:DisassociateKmsKey",
      "logs:ListTagsForResource",
      "logs:ListTagsLogGroup",
      "logs:TagResource",
      "logs:TagLogGroup",
      "logs:UntagResource",
      "sts:GetCallerIdentity",
    ]
    resources = ["*"]
  }

  statement {
    sid = "ManageFlowLogRole"
    actions = [
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:GetRole",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:PutRolePolicy",
      "iam:GetRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
      "iam:PassRole",
    ]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.project_name}-${each.key}-*"]
  }

  statement {
    sid       = "ListTerraformState"
    actions   = ["s3:ListBucket"]
    resources = [local.state_bucket]
  }

  statement {
    sid       = "ReadWriteTerraformState"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${local.state_bucket}/network/${each.key}.tfstate", "${local.state_bucket}/network/${each.key}.tfstate.tflock"]
  }
}

resource "aws_iam_role" "staging_deployer" {
  name                 = "GitHubActions-AWSStagingDeployer"
  assume_role_policy   = data.aws_iam_policy_document.trust["staging"].json
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "staging_deployer" {
  name   = "deploy-network-staging"
  role   = aws_iam_role.staging_deployer.id
  policy = data.aws_iam_policy_document.deployer["staging"].json
}

# The smoke tests run with the staging deployer role, so it also needs to read
# security group rules and route tables (covered by ec2:Describe* above).

resource "aws_iam_role" "prod_deployer" {
  name                 = "GitHubActions-AWSProductionDeployer"
  assume_role_policy   = data.aws_iam_policy_document.trust["prod"].json
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "prod_deployer" {
  name   = "deploy-network-prod"
  role   = aws_iam_role.prod_deployer.id
  policy = data.aws_iam_policy_document.deployer["prod"].json
}
