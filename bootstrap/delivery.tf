data "aws_partition" "current" {}

locals {
  artifact_name = "campusstack-releases-${var.account_id}-${var.region}"
  github_host   = "token.actions.githubusercontent.com"
}

variable "github_repository" {
  description = "GitHub owner/repository for CampusStack."
  type        = string
  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "Use owner/repository."
  }
}

variable "existing_github_oidc_provider_arn" {
  description = "Use the existing account provider ARN when GitHub OIDC is already configured."
  type        = string
  default     = null
}

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.existing_github_oidc_provider_arn == null ? 1 : 0
  url            = "https://${local.github_host}"
  client_id_list = ["sts.amazonaws.com"]
  depends_on     = [data.aws_caller_identity.current]
}

resource "aws_s3_bucket" "releases" {
  bucket        = local.artifact_name
  force_destroy = false
  depends_on    = [data.aws_caller_identity.current]
}
resource "aws_s3_bucket_public_access_block" "releases" {
  bucket                  = aws_s3_bucket.releases.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_versioning" "releases" {
  bucket = aws_s3_bucket.releases.id
  versioning_configuration {
    status = "Enabled"
  }
}
resource "aws_s3_bucket_server_side_encryption_configuration" "releases" {
  bucket = aws_s3_bucket.releases.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
resource "aws_s3_bucket_policy" "releases" {
  bucket = aws_s3_bucket.releases.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Sid      = "DenyInsecureTransport", Effect = "Deny", Principal = "*", Action = "s3:*",
        Resource = [aws_s3_bucket.releases.arn, "${aws_s3_bucket.releases.arn}/*"],
      Condition = { Bool = { "aws:SecureTransport" = "false" } } },
      { Sid      = "RequireCreateOnly", Effect = "Deny", Principal = "*", Action = "s3:PutObject",
        Resource = "${aws_s3_bucket.releases.arn}/releases/*",
      Condition = { StringNotEquals = { "s3:if-none-match" = "*" } } }
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.releases]
}

resource "aws_iam_role" "delivery" {
  for_each = toset(["dev", "test", "prod"])
  name     = "campusstack-${each.key}-delivery"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow", Action = "sts:AssumeRoleWithWebIdentity",
      Principal = { Federated = coalesce(var.existing_github_oidc_provider_arn, try(aws_iam_openid_connect_provider.github[0].arn, null)) },
      Condition = { StringEquals = {
        "${local.github_host}:aud" = "sts.amazonaws.com"
        "${local.github_host}:sub" = "repo:${var.github_repository}:environment:${each.key}"
      } }
    }]
  })
}

resource "aws_iam_role_policy" "delivery" {
  for_each = aws_iam_role.delivery
  role     = each.value.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = "s3:ListBucket", Resource = aws_s3_bucket.state.arn },
      { Effect = "Allow", Action = ["s3:GetObject", "s3:PutObject"], Resource = "${aws_s3_bucket.state.arn}/environments/${each.key}/workload/terraform.tfstate" },
      { Effect = "Allow", Action = ["dynamodb:DescribeTable", "dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:DeleteItem"], Resource = aws_dynamodb_table.locks.arn },
      { Effect = "Allow", Action = ["s3:GetObject", "s3:PutObject"], Resource = "${aws_s3_bucket.releases.arn}/releases/*/app.tar.gz" },
      { Effect = "Allow", Resource = "*", Action = [
        "ec2:Describe*", "autoscaling:Describe*", "elasticloadbalancing:Describe*", "rds:Describe*",
        "rds:ListTagsForResource", "iam:GetRole", "iam:GetRolePolicy", "iam:GetInstanceProfile", "iam:ListRolePolicies",
        "iam:ListAttachedRolePolicies", "iam:ListInstanceProfilesForRole",
        "logs:DescribeLogGroups", "logs:ListTagsForResource", "cloudwatch:DescribeAlarms", "cloudwatch:GetDashboard",
        "cloudwatch:ListTagsForResource", "sns:GetTopicAttributes", "sns:GetSubscriptionAttributes", "sns:ListTagsForResource",
        "elasticloadbalancing:DescribeTags", "ssm:GetParameter"
      ] },
      { Effect = "Allow", Action = "ec2:CreateLaunchTemplateVersion", Resource = "*",
      Condition = { StringEquals = { "aws:ResourceTag/Project" = "CampusStack", "aws:ResourceTag/Environment" = each.key } } },
      { Effect = "Allow", Action = "ec2:RunInstances", Resource = "*",
      Condition = { ArnLike = { "ec2:LaunchTemplate" = "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${var.account_id}:launch-template/*" } } },
      { Effect   = "Allow", Action = "ec2:CreateTags",
        Resource = "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${var.account_id}:volume/*",
      Condition = { StringEquals = { "ec2:CreateAction" = "RunInstances", "aws:RequestTag/Environment" = each.key } } },
      { Effect = "Allow", Action = ["autoscaling:UpdateAutoScalingGroup", "autoscaling:StartInstanceRefresh", "autoscaling:CancelInstanceRefresh"],
      Resource = "arn:${data.aws_partition.current.partition}:autoscaling:${var.region}:${var.account_id}:autoScalingGroup:*:autoScalingGroupName/campusstack-${each.key}" },
      { Effect = "Allow", Action = "iam:PassRole", Resource = "arn:${data.aws_partition.current.partition}:iam::${var.account_id}:role/campusstack-${each.key}-instance",
      Condition = { StringEquals = { "iam:PassedToService" = "ec2.amazonaws.com" } } }
    ]
  })
}

output "artifact_bucket" {
  value = aws_s3_bucket.releases.id
}
output "delivery_role_arns" {
  value = { for name, role in aws_iam_role.delivery : name => role.arn }
}
