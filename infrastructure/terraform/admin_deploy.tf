# The account shares this OIDC provider with other GitHub repositories.
data "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "gallery_admin_deploy_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github_actions.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      # This repository has opted into GitHub's immutable OIDC subject format.
      values = ["repo:DmytroPI-dev@226719527/photo-portfolio@702207404:ref:refs/heads/master"]
    }
  }
}

resource "aws_iam_role" "gallery_admin_deploy" {
  name               = "${local.name_prefix}-gallery-admin-deploy"
  assume_role_policy = data.aws_iam_policy_document.gallery_admin_deploy_trust.json
}

data "aws_iam_policy_document" "gallery_admin_deploy" {
  statement {
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.gallery_admin_assets.arn]
  }

  statement {
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.gallery_admin_assets.arn}/*"]
  }
}

resource "aws_iam_role_policy" "gallery_admin_deploy" {
  name   = "${local.name_prefix}-gallery-admin-deploy"
  role   = aws_iam_role.gallery_admin_deploy.id
  policy = data.aws_iam_policy_document.gallery_admin_deploy.json
}

output "admin_deploy_variables" {
  description = "Public repository variables for the GitHub Actions administrator release."
  value = {
    GALLERY_ADMIN_AWS_REGION        = var.aws_region
    GALLERY_ADMIN_BUCKET            = aws_s3_bucket.gallery_admin_assets.bucket
    GALLERY_ADMIN_DEPLOY_ROLE_ARN   = aws_iam_role.gallery_admin_deploy.arn
    GALLERY_ADMIN_URL               = "https://${var.admin_domain_name}"
    GALLERY_ADMIN_COGNITO_AUTHORITY = "https://cognito-idp.${var.aws_region}.amazonaws.com/${aws_cognito_user_pool.gallery_admin.id}"
    GALLERY_ADMIN_COGNITO_CLIENT_ID = aws_cognito_user_pool_client.gallery_admin.id
    GALLERY_ADMIN_COGNITO_DOMAIN    = "https://${aws_cognito_user_pool_domain.gallery_admin.domain}.auth.${var.aws_region}.amazoncognito.com"
  }
}
