# -----------------------------------------------------------------------------
# Environment: prod — Variables
# -----------------------------------------------------------------------------

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "threetier"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

# --- Networking ---

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
}

variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets"
  type        = list(string)
}

variable "database_subnet_cidrs" {
  description = "CIDR blocks for database subnets"
  type        = list(string)
}

variable "single_nat_gateway" {
  description = "Use single NAT Gateway (false = one per AZ)"
  type        = bool
  default     = false
}

# --- Compute ---

variable "instance_type" {
  description = "EC2 instance type for Beanstalk"
  type        = string
  default     = "t3.medium"
}

variable "min_instances" {
  description = "Minimum instances in ASG"
  type        = number
  default     = 2
}

variable "max_instances" {
  description = "Maximum instances in ASG"
  type        = number
  default     = 10
}

variable "environment_type" {
  description = "SingleInstance or LoadBalanced"
  type        = string
  default     = "LoadBalanced"
}

variable "deployment_policy" {
  description = "Beanstalk deployment policy"
  type        = string
  default     = "RollingWithAdditionalBatch"
}

variable "health_reporting" {
  description = "Health reporting system type"
  type        = string
  default     = "enhanced"
}

variable "root_volume_size" {
  description = "Root EBS volume size in GB"
  type        = number
  default     = 20
}

# --- Database ---

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.medium"
}

variable "allocated_storage" {
  description = "Initial RDS storage in GB"
  type        = number
  default     = 100
}

variable "max_allocated_storage" {
  description = "Max storage for RDS autoscaling in GB"
  type        = number
  default     = 500
}

variable "multi_az" {
  description = "Enable Multi-AZ RDS deployment"
  type        = bool
  default     = true
}

variable "deletion_protection" {
  description = "Enable RDS deletion protection"
  type        = bool
  default     = true
}

variable "skip_final_snapshot" {
  description = "Skip final snapshot on RDS deletion"
  type        = bool
  default     = false
}

variable "performance_insights_enabled" {
  description = "Enable RDS Performance Insights"
  type        = bool
  default     = true
}

variable "log_exports" {
  description = "RDS log types to export"
  type        = list(string)
  default     = ["postgresql", "upgrade"]
}

# --- Frontend ---

variable "price_class" {
  description = "CloudFront price class"
  type        = string
  default     = "PriceClass_200"
}

variable "enable_logging" {
  description = "Enable CloudFront access logging"
  type        = bool
  default     = true
}

# --- Monitoring ---

variable "log_retention_days" {
  description = "CloudWatch Logs retention in days"
  type        = number
  default     = 30
}

variable "enable_enhanced_alarms" {
  description = "Enable enhanced monitoring alarms"
  type        = bool
  default     = true
}
