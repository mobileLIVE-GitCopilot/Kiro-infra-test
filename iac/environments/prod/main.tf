# -----------------------------------------------------------------------------
# Environment: prod — Main (module wiring)
# -----------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Networking
# ---------------------------------------------------------------------------
module "networking" {
  source = "../../modules/networking"

  project_name          = var.project_name
  environment           = var.environment
  vpc_cidr              = var.vpc_cidr
  availability_zones    = var.availability_zones
  public_subnet_cidrs   = var.public_subnet_cidrs
  private_subnet_cidrs  = var.private_subnet_cidrs
  database_subnet_cidrs = var.database_subnet_cidrs
  single_nat_gateway    = var.single_nat_gateway
}

# ---------------------------------------------------------------------------
# Database
# ---------------------------------------------------------------------------
module "database" {
  source = "../../modules/database"

  project_name               = var.project_name
  environment                = var.environment
  vpc_id                     = module.networking.vpc_id
  database_subnet_group_name = module.networking.database_subnet_group_name
  database_security_group_id = module.networking.database_security_group_id

  instance_class               = var.db_instance_class
  allocated_storage            = var.allocated_storage
  max_allocated_storage        = var.max_allocated_storage
  multi_az                     = var.multi_az
  deletion_protection          = var.deletion_protection
  skip_final_snapshot          = var.skip_final_snapshot
  performance_insights_enabled = var.performance_insights_enabled
  log_exports                  = var.log_exports
}

# ---------------------------------------------------------------------------
# Beanstalk
# ---------------------------------------------------------------------------
module "beanstalk" {
  source = "../../modules/beanstalk"

  project_name              = var.project_name
  environment               = var.environment
  vpc_id                    = module.networking.vpc_id
  private_subnet_ids        = module.networking.private_subnet_ids
  public_subnet_ids         = module.networking.public_subnet_ids
  backend_security_group_id = module.networking.backend_security_group_id
  alb_security_group_id     = module.networking.alb_security_group_id

  db_secret_arn = module.database.db_secret_arn
  db_host       = module.database.db_instance_address

  instance_type     = var.instance_type
  min_instances     = var.min_instances
  max_instances     = var.max_instances
  environment_type  = var.environment_type
  deployment_policy = var.deployment_policy
  health_reporting  = var.health_reporting
  root_volume_size  = var.root_volume_size
  node_env          = "production"
  log_level         = "warn"
}

# ---------------------------------------------------------------------------
# Frontend
# ---------------------------------------------------------------------------
module "frontend" {
  source = "../../modules/frontend"

  project_name   = var.project_name
  environment    = var.environment
  price_class    = var.price_class
  enable_logging = var.enable_logging
}

# ---------------------------------------------------------------------------
# Monitoring
# ---------------------------------------------------------------------------
module "monitoring" {
  source = "../../modules/monitoring"

  project_name               = var.project_name
  environment                = var.environment
  beanstalk_environment_name = module.beanstalk.environment_name
  autoscaling_group_name     = module.beanstalk.autoscaling_group_name
  db_instance_id             = module.database.db_instance_id
  cloudfront_distribution_id = module.frontend.cloudfront_distribution_id

  log_retention_days     = var.log_retention_days
  enable_enhanced_alarms = var.enable_enhanced_alarms
}
