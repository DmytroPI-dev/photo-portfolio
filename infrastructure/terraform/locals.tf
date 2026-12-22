data "aws_caller_identity" "current" {}

locals {
  name_prefix = "${var.project}-${var.environment}"

  api_function_name          = "${local.name_prefix}-gallery-api"
  image_worker_function_name = "${local.name_prefix}-image-worker"
  image_worker_queue_name    = "${local.name_prefix}-image-processing"
  api_name                   = "${local.name_prefix}-api"
  metadata_table             = "${local.name_prefix}-gallery-metadata"
  admin_user_pool            = "${local.name_prefix}-gallery-admin"

  # The account ID makes Cognito's globally shared hosted-UI prefix predictable
  # without borrowing any name from the separate Mandelbrot project.
  admin_cognito_domain = "${local.name_prefix}-admin-${data.aws_caller_identity.current.account_id}"

  # Creating CloudFront and allowing the API to publish its hostname are
  # separate operations: external DNS must route the custom hostname first.
  media_distribution_enabled = trimspace(var.media_certificate_arn) != ""
  media_publishing_enabled   = local.media_distribution_enabled && var.media_delivery_ready
  media_base_url             = local.media_publishing_enabled ? "https://${var.media_domain_name}" : ""

  # ACM validation is intentionally separate from creating the admin
  # distribution. This preserves a reviewable, two-apply workflow while DNS is
  # managed outside Terraform in Cloudflare.
  admin_distribution_enabled = trimspace(var.admin_certificate_arn) != ""

  tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
    Repository  = "photo-portfolio"
  }
}
