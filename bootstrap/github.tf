resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# ---- Plan: read-only, for pull requests inside this repository ----
# GitHub gives workflows from forked pull requests no OIDC token.

data "aws_iam_policy_document" "plan_trust" {
  statement {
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
      values   = ["${var.infra_repo_subject}:pull_request"]
    }
  }
}

resource "aws_iam_role" "plan" {
  name                 = "terraform-plan"
  path                 = "/terraform/"
  assume_role_policy   = data.aws_iam_policy_document.plan_trust.json
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "plan_read_only" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ---- Apply: only from the approved GitHub environment ----

data "aws_iam_policy_document" "apply_trust" {
  statement {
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
      values   = ["${var.infra_repo_subject}:environment:${var.apply_environment}"]
    }
  }
}

resource "aws_iam_role" "apply" {
  name                 = "terraform-apply"
  path                 = "/terraform/"
  assume_role_policy   = data.aws_iam_policy_document.apply_trust.json
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "apply_read_only" {
  role       = aws_iam_role.apply.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# The most any role created by the apply role can ever do: publish site files
# and invalidate caches. Without it, "may create IAM roles" means "is admin".
data "aws_iam_policy_document" "site_deploy_boundary" {
  statement {
    actions = [
      "s3:ListBucket",
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
    ]
    resources = [
      "arn:aws:s3:::petatron-site-*",
      "arn:aws:s3:::petatron-site-*/*",
    ]
  }

  statement {
    actions = [
      "cloudfront:CreateInvalidation",
      "cloudfront:GetInvalidation",
    ]
    resources = ["arn:aws:cloudfront::${local.account_id}:distribution/*"]
  }
}

resource "aws_iam_policy" "site_deploy_boundary" {
  name        = "site-deploy-boundary"
  path        = "/terraform/"
  description = "Upper limit for every role created under /site-deploy/"
  policy      = data.aws_iam_policy_document.site_deploy_boundary.json
}

data "aws_iam_policy_document" "apply" {
  statement {
    sid = "WebsiteServices"
    actions = [
      "acm:*",
      "cloudfront:*",
      "pricingplanmanager:*",
      "route53:*",
      "wafv2:*",
    ]
    resources = ["*"]
  }

  statement {
    sid       = "SiteBuckets"
    actions   = ["s3:*"]
    resources = ["arn:aws:s3:::petatron-site-*", "arn:aws:s3:::petatron-site-*/*"]
  }

  statement {
    sid       = "StateObjects"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["${aws_s3_bucket.state.arn}/stacks/*"]
  }

  statement {
    sid       = "StateLocks"
    actions   = ["s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/stacks/*.tflock"]
  }

  statement {
    sid = "CreateDeployRolesWithinBoundary"
    actions = [
      "iam:CreateRole",
      "iam:PutRolePolicy",
      "iam:PutRolePermissionsBoundary",
    ]
    resources = ["arn:aws:iam::${local.account_id}:role/site-deploy/*"]

    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = [aws_iam_policy.site_deploy_boundary.arn]
    }
  }

  statement {
    sid = "MaintainDeployRoles"
    actions = [
      "iam:DeleteRole",
      "iam:DeleteRolePolicy",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:UpdateRole",
    ]
    resources = ["arn:aws:iam::${local.account_id}:role/site-deploy/*"]
  }
}

resource "aws_iam_role_policy" "apply" {
  name   = "website-infrastructure"
  role   = aws_iam_role.apply.id
  policy = data.aws_iam_policy_document.apply.json
}
