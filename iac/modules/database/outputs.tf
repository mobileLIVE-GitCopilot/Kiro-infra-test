# -----------------------------------------------------------------------------
# Module: database — Outputs
# -----------------------------------------------------------------------------

output "db_instance_address" {
  description = "RDS instance hostname"
  value       = module.rds.db_instance_address
}

output "db_instance_endpoint" {
  description = "RDS instance endpoint (host:port)"
  value       = module.rds.db_instance_endpoint
}

output "db_instance_arn" {
  description = "RDS instance ARN"
  value       = module.rds.db_instance_arn
}

output "db_instance_id" {
  description = "RDS instance identifier"
  value       = module.rds.db_instance_identifier
}

output "db_secret_arn" {
  description = "Secrets Manager secret ARN"
  value       = aws_secretsmanager_secret.rds_credentials.arn
}

output "db_name" {
  description = "Database name"
  value       = var.db_name
}
