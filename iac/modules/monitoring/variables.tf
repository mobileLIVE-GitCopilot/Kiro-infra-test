# -----------------------------------------------------------------------------
# Module: monitoring — Variables
# Purpose: CloudWatch log groups, metric alarms, dashboard
# -----------------------------------------------------------------------------

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, qa, prod)"
  type        = string
}

variable "beanstalk_environment_name" {
  description = "Beanstalk environment name for metrics"
  type        = string
}

variable "autoscaling_group_name" {
  description = "ASG name for EC2 metrics"
  type        = string
}

variable "db_instance_id" {
  description = "RDS instance identifier for metrics"
  type        = string
}

variable "cloudfront_distribution_id" {
  description = "CloudFront distribution ID for metrics"
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period in days"
  type        = number
  default     = 30
}

variable "enable_enhanced_alarms" {
  description = "Enable additional qa/prod alarms"
  type        = bool
  default     = false
}

variable "alarm_sns_topic_arn" {
  description = "SNS topic ARN for alarm notifications (null = create new)"
  type        = string
  default     = null
}

variable "tags" {
  description = "Additional tags"
  type        = map(string)
  default     = {}
}
