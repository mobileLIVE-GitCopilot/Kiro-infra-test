# -----------------------------------------------------------------------------
# Module: database — Main
# Purpose: RDS PostgreSQL instance + Secrets Manager credentials
# -----------------------------------------------------------------------------

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  db_username = "dbadmin"
}

# ---------------------------------------------------------------------------
# Random password for initial DB credentials
# ---------------------------------------------------------------------------
resource "random_password" "db_password" {
  length           = 24
  special          = true
  override_special = "!#$%^&*()-_=+[]{}|:,.<>?"
}

# ---------------------------------------------------------------------------
# RDS PostgreSQL using terraform-aws-modules/rds/aws
# ---------------------------------------------------------------------------
module "rds" {
  source  = "terraform-aws-modules/rds/aws"
  version = "6.10.0"

  identifier = "${local.name_prefix}-postgres"

  engine               = "postgres"
  engine_version       = var.engine_version
  family               = "postgres16"
  major_engine_version = "16"
  instance_class       = var.instance_class

  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true
  kms_key_id            = var.kms_key_id

  db_name  = var.db_name
  username = local.db_username
  port     = 5432

  multi_az = var.multi_az

  # Networking — use existing subnet group from networking module
  create_db_subnet_group = false
  db_subnet_group_name   = var.database_subnet_group_name
  vpc_security_group_ids = [var.database_security_group_id]

  # Backup and maintenance
  backup_retention_period          = var.backup_retention_period
  deletion_protection              = var.deletion_protection
  skip_final_snapshot              = var.skip_final_snapshot
  final_snapshot_identifier_prefix = "${local.name_prefix}-final"

  # Performance Insights
  performance_insights_enabled = var.performance_insights_enabled

  # CloudWatch log exports
  enabled_cloudwatch_logs_exports = var.log_exports

  # Parameter group
  create_db_parameter_group = true
  parameters = [
    {
      name  = "log_connections"
      value = "1"
    },
    {
      name  = "log_disconnections"
      value = "1"
    }
  ]

  # Use random password
  manage_master_user_password = false
  password                    = random_password.db_password.result

  tags = merge(var.tags, {
    Module = "database"
    Tier   = "data"
  })
}

# ---------------------------------------------------------------------------
# Secrets Manager — store DB credentials
# ---------------------------------------------------------------------------
resource "aws_secretsmanager_secret" "rds_credentials" {
  name        = "${var.project_name}/${var.environment}/rds-credentials"
  description = "RDS PostgreSQL credentials for ${local.name_prefix}"

  tags = merge(var.tags, {
    Module = "database"
  })
}

resource "aws_secretsmanager_secret_version" "rds_credentials" {
  secret_id = aws_secretsmanager_secret.rds_credentials.id
  secret_string = jsonencode({
    username = local.db_username
    password = random_password.db_password.result
    host     = module.rds.db_instance_address
    port     = 5432
    dbname   = var.db_name
  })
}
