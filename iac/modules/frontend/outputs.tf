# -----------------------------------------------------------------------------
# Module: frontend — Outputs
# -----------------------------------------------------------------------------

output "s3_bucket_arn" {
  description = "S3 bucket ARN"
  value       = module.frontend_bucket.s3_bucket_arn
}

output "s3_bucket_name" {
  description = "S3 bucket name"
  value       = module.frontend_bucket.s3_bucket_id
}

output "s3_bucket_regional_domain_name" {
  description = "S3 bucket regional domain name"
  value       = module.frontend_bucket.s3_bucket_bucket_regional_domain_name
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID"
  value       = module.cloudfront.cloudfront_distribution_id
}

output "cloudfront_distribution_arn" {
  description = "CloudFront distribution ARN"
  value       = module.cloudfront.cloudfront_distribution_arn
}

output "cloudfront_distribution_domain" {
  description = "CloudFront distribution domain name"
  value       = module.cloudfront.cloudfront_distribution_domain_name
}

output "cloudfront_oac_id" {
  description = "Origin Access Control ID"
  value       = aws_cloudfront_origin_access_control.frontend.id
}
