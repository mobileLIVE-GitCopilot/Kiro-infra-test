# -----------------------------------------------------------------------------
# Module: beanstalk — Outputs
# -----------------------------------------------------------------------------

output "application_name" {
  description = "Beanstalk application name"
  value       = aws_elastic_beanstalk_application.app.name
}

output "environment_name" {
  description = "Beanstalk environment name"
  value       = aws_elastic_beanstalk_environment.env.name
}

output "environment_id" {
  description = "Beanstalk environment ID"
  value       = aws_elastic_beanstalk_environment.env.id
}

output "environment_cname" {
  description = "Beanstalk environment CNAME"
  value       = aws_elastic_beanstalk_environment.env.cname
}

output "endpoint_url" {
  description = "Beanstalk environment endpoint URL"
  value       = aws_elastic_beanstalk_environment.env.endpoint_url
}

output "autoscaling_group_name" {
  description = "Auto Scaling Group name (for monitoring)"
  value       = aws_elastic_beanstalk_environment.env.autoscaling_groups[0]
}

output "instance_profile_arn" {
  description = "IAM instance profile ARN"
  value       = aws_iam_instance_profile.ec2_instance.arn
}
