# The administrator bundle contains no credentials. Cognito and API Gateway
# protect its useful operations, while this private S3 origin prevents direct
# bucket reads and leaves CloudFront as the sole HTTPS delivery path.
resource "aws_s3_bucket" "gallery_admin_assets" {
  bucket = "${local.name_prefix}-gallery-admin-${data.aws_caller_identity.current.account_id}"

  tags = local.tags
}

resource "aws_s3_bucket_public_access_block" "gallery_admin_assets" {
  bucket = aws_s3_bucket.gallery_admin_assets.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "gallery_admin_assets" {
  bucket = aws_s3_bucket.gallery_admin_assets.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "gallery_admin_assets" {
  bucket = aws_s3_bucket.gallery_admin_assets.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# CloudFront requires an ACM certificate in us-east-1. The ARN variable keeps
# certificate validation and distribution creation as separate, manual review
# points while Cloudflare remains the external DNS authority.
resource "aws_acm_certificate" "gallery_admin" {
  provider          = aws.us_east_1
  domain_name       = var.admin_domain_name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_cloudfront_origin_access_control" "gallery_admin" {
  count = local.admin_distribution_enabled ? 1 : 0

  name                              = "${local.name_prefix}-gallery-admin"
  description                       = "Signed CloudFront reads from the private administrator SPA origin."
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "gallery_admin" {
  count = local.admin_distribution_enabled ? 1 : 0

  enabled             = true
  is_ipv6_enabled     = true
  comment             = "Cognito-protected gallery administrator SPA from a private S3 origin."
  aliases             = [var.admin_domain_name]
  default_root_object = "index.html"
  price_class         = "PriceClass_100"

  origin {
    domain_name              = aws_s3_bucket.gallery_admin_assets.bucket_regional_domain_name
    origin_id                = "gallery-admin-assets-s3"
    origin_access_control_id = aws_cloudfront_origin_access_control.gallery_admin[0].id
  }

  # HTML must turn over immediately after a deploy. This also makes the SPA
  # callback and client-side routes recover from S3's private-origin 403.
  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = "gallery-admin-assets-s3"
    compress         = true

    viewer_protocol_policy = "redirect-to-https"
    min_ttl                = 0
    default_ttl            = 0
    max_ttl                = 300

    forwarded_values {
      query_string = false

      cookies {
        forward = "none"
      }
    }
  }

  # Vite fingerprints production assets, so these files are safe to cache for
  # a year without CloudFront invalidations. The deployment script uploads
  # assets before the short-lived index document references them.
  ordered_cache_behavior {
    path_pattern     = "assets/*"
    allowed_methods  = ["GET", "HEAD"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = "gallery-admin-assets-s3"
    compress         = true

    viewer_protocol_policy = "redirect-to-https"
    min_ttl                = 0
    default_ttl            = 31536000
    max_ttl                = 31536000

    forwarded_values {
      query_string = false

      cookies {
        forward = "none"
      }
    }
  }

  # S3 returns 403 for unknown keys through a private origin. Rewriting it to
  # index.html lets React Router receive /auth/callback and render its routes.
  custom_error_response {
    error_code            = 403
    response_code         = 200
    response_page_path    = "/index.html"
    error_caching_min_ttl = 0
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = var.admin_certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }
}

data "aws_iam_policy_document" "gallery_admin_assets_cloudfront" {
  count = local.admin_distribution_enabled ? 1 : 0

  statement {
    sid    = "AllowCloudFrontReadOnly"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.gallery_admin_assets.arn}/*"]

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.gallery_admin[0].arn]
    }
  }
}

resource "aws_s3_bucket_policy" "gallery_admin_assets_cloudfront" {
  count = local.admin_distribution_enabled ? 1 : 0

  bucket = aws_s3_bucket.gallery_admin_assets.id
  policy = data.aws_iam_policy_document.gallery_admin_assets_cloudfront[0].json
}
