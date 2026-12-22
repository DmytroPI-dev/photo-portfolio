variable "aws_profile" {
  description = "Local AWS CLI profile used by Terraform. CI will use OIDC instead."
  type        = string
  default     = "default"
}

variable "aws_region" {
  description = "Primary AWS region for the API and DynamoDB table."
  type        = string
  default     = "eu-central-1"
}

variable "project" {
  description = "Project name used for resource naming and tags."
  type        = string
  default     = "photo-portfolio"
}

variable "environment" {
  description = "Deployment environment name."
  type        = string
  default     = "prod"
}

variable "lambda_package_path" {
  description = "Path to the ARM64 Lambda zip produced by scripts/package-gallery-api.sh."
  type        = string
  default     = "../../services/gallery-api/build/gallery-api.zip"
}

variable "api_memory_size" {
  description = "Memory assigned to the metadata API Lambda in megabytes."
  type        = number
  default     = 256
}

variable "api_timeout_seconds" {
  description = "Maximum execution time for the metadata API Lambda."
  type        = number
  default     = 10
}

variable "image_worker_image_uri" {
  description = "Immutable ARM64 ECR image URI for the image worker. Leave empty for the initial queue and bucket bootstrap apply."
  type        = string
  default     = ""
}

variable "image_worker_memory_size" {
  description = "Memory assigned to the libvips image worker in megabytes."
  type        = number
  default     = 2048
}

variable "image_worker_timeout_seconds" {
  description = "Maximum duration for one image processing attempt."
  type        = number
  default     = 120
}

variable "media_domain_name" {
  description = "Dedicated public hostname for immutable processed-image URLs. Cloudflare manages its DNS-only record."
  type        = string
  default     = "media.photo-gallery.i-dmytro.org"
}

variable "media_certificate_arn" {
  description = "Issued us-east-1 ACM certificate ARN for media_domain_name. Leave empty during certificate DNS validation to defer the CloudFront distribution."
  type        = string
  default     = ""
}

variable "media_delivery_ready" {
  description = "Set true only after media_domain_name is DNS-routed to the deployed CloudFront distribution and its public delivery has been verified. Enables uploaded-photo publishing."
  type        = bool
  default     = false
}

variable "admin_domain_name" {
  description = "Dedicated hostname for the Cognito-protected administrator SPA. Cloudflare manages its DNS-only record."
  type        = string
  default     = "admin.photo-gallery.i-dmytro.org"
}

variable "admin_certificate_arn" {
  description = "Issued us-east-1 ACM certificate ARN for admin_domain_name. Leave empty during DNS validation to defer the admin CloudFront distribution."
  type        = string
  default     = ""
}

variable "log_retention_days" {
  description = "CloudWatch log retention for the API Lambda and HTTP API."
  type        = number
  default     = 14
}

variable "allowed_cors_origins" {
  description = "Browser origins permitted to call the public metadata API."
  type        = list(string)
  default = [
    "http://localhost:5173",
    "http://127.0.0.1:5173",
    "http://localhost:5174",
    "http://127.0.0.1:5174",
    "https://photo-gallery.i-dmytro.org",
    "https://admin.photo-gallery.i-dmytro.org",
  ]
}

variable "admin_upload_cors_origins" {
  description = "Admin browser origins permitted to POST originals to the private S3 bucket with a constrained pre-signed form."
  type        = list(string)
  default = [
    "http://localhost:5174",
    "http://127.0.0.1:5174",
    "https://admin.photo-gallery.i-dmytro.org",
  ]
}

variable "admin_callback_urls" {
  description = "OAuth callback URLs for the Chakra UI administrator SPA. The production hostname is reserved until its CloudFront distribution is deployed."
  type        = list(string)
  default = [
    "http://localhost:5174/auth/callback",
    "http://127.0.0.1:5174/auth/callback",
    "https://admin.photo-gallery.i-dmytro.org/auth/callback",
  ]
}

variable "admin_logout_urls" {
  description = "Allowed Cognito sign-out destinations for the administrator SPA."
  type        = list(string)
  default = [
    "http://localhost:5174/",
    "http://127.0.0.1:5174/",
    "https://admin.photo-gallery.i-dmytro.org/",
    "https://photo-gallery.i-dmytro.org/",
  ]
}

variable "billing_alert_email" {
  description = "Email address for AWS Budget and Cost Anomaly Detection alerts. Keep the value in ignored terraform.tfvars."
  type        = string
  sensitive   = true
}

variable "service_anomaly_monitor_arn" {
  description = "Existing account-wide Cost Anomaly Detection SERVICE monitor ARN. Keep the account-specific value in ignored terraform.tfvars."
  type        = string
}
