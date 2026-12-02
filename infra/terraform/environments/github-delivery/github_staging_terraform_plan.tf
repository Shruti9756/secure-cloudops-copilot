data "aws_iam_policy_document" "github_staging_terraform_plan_trust" {
  statement {
    sid     = "AllowOnlyThisRepositoryAndBranch"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:Shruti9756@103516233/secure-cloudops-copilot@1323171008:ref:refs/heads/codex/v04-aws-platform",
      ]
    }
  }
}

resource "aws_iam_role" "github_staging_terraform_plan" {
  name                 = "secure-cloudops-github-staging-terraform-plan"
  description          = "Manual GitHub plan-only access to staging Terraform state; cannot modify AWS resources."
  assume_role_policy   = data.aws_iam_policy_document.github_staging_terraform_plan_trust.json
  max_session_duration = 3600

  tags = {
    Purpose = "staging-terraform-plan-only"
  }
}

data "aws_iam_policy_document" "github_staging_terraform_plan" {
  statement {
    sid       = "ReadOnlyStagingTerraformState"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["arn:aws:s3:::secure-cloudops-copilot-tfstate-291667884598-us-east-1/states/staging/platform.tfstate"]
  }

  statement {
    sid       = "ListOnlyStagingTerraformStatePrefix"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::secure-cloudops-copilot-tfstate-291667884598-us-east-1"]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["states/staging/platform.tfstate*"]
    }
  }

  statement {
    sid       = "ReadStagingStateBucketLocation"
    effect    = "Allow"
    actions   = ["s3:GetBucketLocation"]
    resources = ["arn:aws:s3:::secure-cloudops-copilot-tfstate-291667884598-us-east-1"]
  }

  statement {
    sid    = "LockOnlyTheStagingTerraformState"
    effect = "Allow"

    actions = [
      "s3:DeleteObject",
      "s3:GetObject",
      "s3:PutObject",
    ]

    resources = [
      "arn:aws:s3:::secure-cloudops-copilot-tfstate-291667884598-us-east-1/states/staging/platform.tfstate.tflock",
    ]
  }

  statement {
    sid       = "VerifyTheTemporaryAWSIdentity"
    effect    = "Allow"
    actions   = ["sts:GetCallerIdentity"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "github_staging_terraform_plan" {
  name   = "plan-only-secure-cloudops-staging-terraform"
  role   = aws_iam_role.github_staging_terraform_plan.name
  policy = data.aws_iam_policy_document.github_staging_terraform_plan.json
}

output "github_staging_terraform_plan_role_arn" {
  description = "GitHub OIDC role for a manually triggered, state-locked, no-refresh staging Terraform plan."
  value       = aws_iam_role.github_staging_terraform_plan.arn
}
