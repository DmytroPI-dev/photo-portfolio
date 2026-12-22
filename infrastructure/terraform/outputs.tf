output "api_base_url" {
  description = "Generated API Gateway base URL for the public gallery metadata API."
  value       = aws_apigatewayv2_api.gallery.api_endpoint
}

output "api_function_name" {
  description = "Gallery metadata Lambda function name."
  value       = aws_lambda_function.gallery_api.function_name
}

output "metadata_table_name" {
  description = "DynamoDB table reserved for gallery metadata."
  value       = aws_dynamodb_table.gallery_metadata.name
}

output "originals_bucket_name" {
  description = "Private S3 bucket receiving administrator-uploaded original images."
  value       = aws_s3_bucket.gallery_originals.bucket
}

output "derivatives_bucket_name" {
  description = "Private S3 bucket for normalized image derivatives."
  value       = aws_s3_bucket.gallery_derivatives.bucket
}

output "media_certificate_arn" {
  description = "ACM certificate ARN awaiting or completed DNS validation for the media hostname."
  value       = aws_acm_certificate.gallery_media.arn
}

output "media_certificate_dns_validation" {
  description = "CNAME record details to create in Cloudflare as DNS-only for ACM validation."
  value = [for option in aws_acm_certificate.gallery_media.domain_validation_options : {
    name  = option.resource_record_name
    type  = option.resource_record_type
    value = option.resource_record_value
  }]
}

output "media_distribution_domain_name" {
  description = "Generated CloudFront hostname for the media distribution after media_certificate_arn is configured."
  value       = try(aws_cloudfront_distribution.gallery_media[0].domain_name, null)
}

output "media_base_url" {
  description = "Public base URL the API uses for ready derivative sources after DNS routing is verified and media_delivery_ready is enabled."
  value       = local.media_publishing_enabled ? local.media_base_url : null
}

output "image_worker_repository_url" {
  description = "ECR repository where the ARM64 image worker container is pushed."
  value       = aws_ecr_repository.gallery_image_worker.repository_url
}

output "image_processing_queue_url" {
  description = "SQS queue receiving S3 original-upload notifications."
  value       = aws_sqs_queue.gallery_image_processing.url
}

output "image_processing_dlq_url" {
  description = "SQS dead-letter queue for repeatedly failing image jobs."
  value       = aws_sqs_queue.gallery_image_processing_dlq.url
}

output "image_worker_function_name" {
  description = "Image worker Lambda name once an image URI has been supplied."
  value       = try(aws_lambda_function.gallery_image_worker[0].function_name, null)
}

output "metadata_table_arn" {
  description = "DynamoDB table ARN for the upcoming repository and seed command."
  value       = aws_dynamodb_table.gallery_metadata.arn
}

output "cost_anomaly_monitor_arn" {
  description = "External account-wide Cost Anomaly Detection service monitor ARN used by this project's alert subscription."
  value       = var.service_anomaly_monitor_arn
}

output "admin_cognito_issuer" {
  description = "Cognito issuer used by API Gateway's future protected admin routes."
  value       = "https://cognito-idp.${var.aws_region}.amazonaws.com/${aws_cognito_user_pool.gallery_admin.id}"
}

output "admin_cognito_domain" {
  description = "Cognito hosted-UI base domain for the administrator SPA."
  value       = "https://${aws_cognito_user_pool_domain.gallery_admin.domain}.auth.${var.aws_region}.amazoncognito.com"
}

output "admin_cognito_client_id" {
  description = "Public OAuth client ID for the Chakra UI administrator SPA; it is not a secret."
  value       = aws_cognito_user_pool_client.gallery_admin.id
}

output "admin_assets_bucket_name" {
  description = "Private S3 bucket for the deployed administrator SPA build."
  value       = aws_s3_bucket.gallery_admin_assets.bucket
}

output "admin_certificate_arn" {
  description = "ACM certificate ARN awaiting or completed DNS validation for the administrator hostname."
  value       = aws_acm_certificate.gallery_admin.arn
}

output "admin_certificate_dns_validation" {
  description = "CNAME record details to create in Cloudflare as DNS-only for administrator ACM validation."
  value = [for option in aws_acm_certificate.gallery_admin.domain_validation_options : {
    name  = option.resource_record_name
    type  = option.resource_record_type
    value = option.resource_record_value
  }]
}

output "admin_distribution_id" {
  description = "CloudFront distribution ID for the administrator SPA after admin_certificate_arn is configured."
  value       = try(aws_cloudfront_distribution.gallery_admin[0].id, null)
}

output "admin_distribution_domain_name" {
  description = "Generated CloudFront hostname for the administrator SPA after admin_certificate_arn is configured."
  value       = try(aws_cloudfront_distribution.gallery_admin[0].domain_name, null)
}
