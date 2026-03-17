# -----------------------------------------------------------------------------
# Environment: prod — Outputs
# -----------------------------------------------------------------------------

output "vpc_id" {
  description = "VPC ID"
  value       = module.networking.vpc_id
}

output "beanstalk_endpoint_url" {
  description = "Beanstalk environment endpoint URL"
  value       = module.beanstalk.endpoint_url
}

output "beanstalk_cname" {
  description = "Beanstalk environment CNAME"
  value       = module.beanstalk.environment_cname
}

output "db_instance_endpoint" {
  description = "RDS instance endpoint"
  value       = module.database.db_instance_endpoint
}

output "cloudfront_domain_name" {
  description = "CloudFront distribution domain name"
  value       = module.frontend.cloudfront_distribution_domain
}

output "s3_bucket_name" {
  description = "Frontend S3 bucket name"
  value       = module.frontend.s3_bucket_name
}

output "dashboard_arn" {
  description = "CloudWatch dashboard ARN"
  value       = module.monitoring.dashboard_arn
}
