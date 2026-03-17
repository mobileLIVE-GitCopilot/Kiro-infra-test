# -----------------------------------------------------------------------------
# Module: beanstalk — Variables
# Purpose: Elastic Beanstalk application + environment + IAM
# -----------------------------------------------------------------------------

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, qa, prod)"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID from networking module"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for EC2 instances"
  type        = list(string)
}

variable "public_subnet_ids" {
  description = "Public subnet IDs for ALB (if LoadBalanced)"
  type        = list(string)
}

variable "backend_security_group_id" {
  description = "Security group ID for backend instances"
  type        = string
}

variable "alb_security_group_id" {
  description = "Security group ID for ALB"
  type        = string
}

variable "db_secret_arn" {
  description = "Secrets Manager ARN for DB credentials"
  type        = string
}

variable "db_host" {
  description = "RDS endpoint hostname"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "min_instances" {
  description = "Minimum instances in ASG"
  type        = number
  default     = 1
}

variable "max_instances" {
  description = "Maximum instances in ASG"
  type        = number
  default     = 1
}

variable "environment_type" {
  description = "SingleInstance or LoadBalanced"
  type        = string
  default     = "SingleInstance"
}

variable "solution_stack_name" {
  description = "Beanstalk solution stack"
  type        = string
  default     = "64bit Amazon Linux 2023 v6.5.0 running Node.js 20"
}

variable "deployment_policy" {
  description = "Deployment policy"
  type        = string
  default     = "AllAtOnce"
}

variable "health_reporting" {
  description = "Health reporting system type"
  type        = string
  default     = "basic"
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "app"
}

variable "node_env" {
  description = "NODE_ENV value"
  type        = string
  default     = "development"
}

variable "log_level" {
  description = "Application log level"
  type        = string
  default     = "info"
}

variable "root_volume_size" {
  description = "Root EBS volume size in GB"
  type        = number
  default     = 10
}

variable "tags" {
  description = "Additional tags"
  type        = map(string)
  default     = {}
}
