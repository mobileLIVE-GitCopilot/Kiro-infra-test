# Module Specifications: Three-Tier Application Infrastructure

**Branch**: `001-three-tier-app`
**Date**: 2026-02-20

---

## Module Overview

| Module       | Path                      | Purpose                                | Upstream Dependencies          |
|--------------|---------------------------|----------------------------------------|--------------------------------|
| networking   | `iac/modules/networking/`  | VPC, subnets, NAT, security groups    | terraform-aws-modules/vpc/aws  |
| beanstalk    | `iac/modules/beanstalk/`   | EB application, environment, IAM       | None (direct resources)        |
| database     | `iac/modules/database/`    | RDS PostgreSQL, Secrets Manager        | terraform-aws-modules/rds/aws  |
| frontend     | `iac/modules/frontend/`    | S3 bucket, CloudFront, OAC            | terraform-aws-modules/s3-bucket/aws, terraform-aws-modules/cloudfront/aws |
| monitoring   | `iac/modules/monitoring/`  | CloudWatch logs, alarms, dashboard     | None (direct resources)        |

### Module Dependency Graph

```
networking ──┬──► beanstalk ──┬──► monitoring
             │                │
             ├──► database  ──┤
             │                │
             └──► frontend  ──┘
```

All modules depend on `networking` for VPC and subnet IDs.
The `monitoring` module depends on outputs from `beanstalk`,
`database`, and `frontend` for resource identifiers and
metric sources.

---

## Module: networking

**Path**: `iac/modules/networking/`
**Purpose**: Creates the VPC with three-tier subnet layout,
Internet Gateway, NAT Gateway(s), route tables, and security
groups for all tiers.

### Input Variables

| Variable                | Type          | Required | Default     | Description                                    |
|-------------------------|---------------|----------|-------------|------------------------------------------------|
| `project_name`          | `string`      | yes      | —           | Project name for resource naming               |
| `environment`           | `string`      | yes      | —           | Environment name (dev, qa, prod)               |
| `vpc_cidr`              | `string`      | yes      | —           | VPC CIDR block (e.g., 10.0.0.0/16)            |
| `availability_zones`    | `list(string)`| yes      | —           | List of AZs (2 minimum)                        |
| `public_subnet_cidrs`   | `list(string)`| yes      | —           | CIDR blocks for public subnets                 |
| `private_subnet_cidrs`  | `list(string)`| yes      | —           | CIDR blocks for private subnets                |
| `database_subnet_cidrs` | `list(string)`| yes      | —           | CIDR blocks for database subnets               |
| `single_nat_gateway`    | `bool`        | no       | `true`      | Use single NAT Gateway (cost savings)          |
| `enable_dns_hostnames`  | `bool`        | no       | `true`      | Enable DNS hostnames in VPC                    |
| `tags`                  | `map(string)` | no       | `{}`        | Additional tags for all resources              |

### Output Values

| Output                     | Type          | Description                                       |
|----------------------------|---------------|---------------------------------------------------|
| `vpc_id`                   | `string`      | VPC ID                                            |
| `public_subnet_ids`        | `list(string)`| Public subnet IDs                                 |
| `private_subnet_ids`       | `list(string)`| Private subnet IDs                                |
| `database_subnet_ids`      | `list(string)`| Database subnet IDs                               |
| `database_subnet_group_name` | `string`   | RDS subnet group name                             |
| `alb_security_group_id`    | `string`      | Security group ID for load balancer               |
| `backend_security_group_id`| `string`      | Security group ID for backend instances           |
| `database_security_group_id`| `string`     | Security group ID for RDS                         |

### Internal Resources

- `terraform-aws-modules/vpc/aws` v6.6.0 — VPC, subnets, IGW,
  NAT, route tables
- `aws_security_group` × 3 — ALB, backend, database
- `aws_security_group_rule` × 6+ — ingress/egress rules

---

## Module: beanstalk

**Path**: `iac/modules/beanstalk/`
**Purpose**: Creates the Elastic Beanstalk application,
environment, IAM instance profile, and service role for the
Node.js backend.

### Input Variables

| Variable                    | Type          | Required | Default          | Description                                     |
|-----------------------------|---------------|----------|------------------|-------------------------------------------------|
| `project_name`              | `string`      | yes      | —                | Project name for resource naming                |
| `environment`               | `string`      | yes      | —                | Environment name (dev, qa, prod)                |
| `vpc_id`                    | `string`      | yes      | —                | VPC ID from networking module                   |
| `private_subnet_ids`        | `list(string)`| yes      | —                | Private subnet IDs for EC2 instances            |
| `public_subnet_ids`         | `list(string)`| yes      | —                | Public subnet IDs for ALB (if LoadBalanced)     |
| `backend_security_group_id` | `string`      | yes      | —                | Security group ID for backend instances         |
| `alb_security_group_id`     | `string`      | yes      | —                | Security group ID for ALB                       |
| `instance_type`             | `string`      | no       | `"t3.micro"`     | EC2 instance type                               |
| `min_instances`             | `number`      | no       | `1`              | Minimum instances in ASG                        |
| `max_instances`             | `number`      | no       | `1`              | Maximum instances in ASG                        |
| `environment_type`          | `string`      | no       | `"SingleInstance"`| `SingleInstance` or `LoadBalanced`              |
| `solution_stack_name`       | `string`      | no       | (latest Node.js 20 on AL2023) | Beanstalk solution stack       |
| `deployment_policy`         | `string`      | no       | `"AllAtOnce"`    | Deployment policy                               |
| `health_reporting`          | `string`      | no       | `"basic"`        | Health reporting system type                    |
| `db_secret_arn`             | `string`      | yes      | —                | Secrets Manager ARN for DB credentials          |
| `db_host`                   | `string`      | yes      | —                | RDS endpoint hostname                           |
| `db_name`                   | `string`      | no       | `"app"`          | Database name                                   |
| `node_env`                  | `string`      | no       | `"development"`  | NODE_ENV value                                  |
| `log_level`                 | `string`      | no       | `"info"`         | Application log level                           |
| `root_volume_size`          | `number`      | no       | `10`             | Root EBS volume size in GB                      |
| `tags`                      | `map(string)` | no       | `{}`             | Additional tags                                 |

### Output Values

| Output                     | Type     | Description                                    |
|----------------------------|----------|------------------------------------------------|
| `application_name`         | `string` | Beanstalk application name                     |
| `environment_name`         | `string` | Beanstalk environment name                     |
| `environment_id`           | `string` | Beanstalk environment ID                       |
| `environment_cname`        | `string` | Beanstalk environment CNAME                    |
| `endpoint_url`             | `string` | Beanstalk environment endpoint URL             |
| `autoscaling_group_name`   | `string` | Auto Scaling Group name (for monitoring)       |
| `instance_profile_arn`     | `string` | IAM instance profile ARN                       |

### Internal Resources

- `aws_elastic_beanstalk_application` — EB application
- `aws_elastic_beanstalk_environment` — EB environment with
  all option settings (VPC, instances, scaling, deployment,
  environment variables, logging)
- `aws_iam_role` — EC2 instance role
- `aws_iam_instance_profile` — instance profile
- `aws_iam_role_policy_attachment` × 4+ — managed policies
  (AWSElasticBeanstalkWebTier, CloudWatchLogsFullAccess,
  SecretsManagerReadWrite, AmazonSSMManagedInstanceCore)
- `aws_iam_role` — Beanstalk service role
- `aws_iam_role_policy_attachment` × 2 — service role policies

---

## Module: database

**Path**: `iac/modules/database/`
**Purpose**: Creates the RDS PostgreSQL instance and stores
credentials in AWS Secrets Manager.

### Input Variables

| Variable                       | Type          | Required | Default        | Description                                    |
|--------------------------------|---------------|----------|----------------|------------------------------------------------|
| `project_name`                 | `string`      | yes      | —              | Project name for resource naming               |
| `environment`                  | `string`      | yes      | —              | Environment name (dev, qa, prod)               |
| `vpc_id`                       | `string`      | yes      | —              | VPC ID from networking module                  |
| `database_subnet_group_name`   | `string`      | yes      | —              | DB subnet group name from networking module    |
| `database_security_group_id`   | `string`      | yes      | —              | Security group ID for RDS                      |
| `engine_version`               | `string`      | no       | `"16.4"`       | PostgreSQL engine version                      |
| `instance_class`               | `string`      | no       | `"db.t3.micro"`| RDS instance class                             |
| `allocated_storage`            | `number`      | no       | `20`           | Initial storage in GB                          |
| `max_allocated_storage`        | `number`      | no       | `50`           | Max storage for autoscaling in GB              |
| `multi_az`                     | `bool`        | no       | `false`        | Enable Multi-AZ deployment                     |
| `backup_retention_period`      | `number`      | no       | `1`            | Backup retention in days                       |
| `deletion_protection`          | `bool`        | no       | `false`        | Enable deletion protection                     |
| `skip_final_snapshot`          | `bool`        | no       | `true`         | Skip final snapshot on deletion                |
| `performance_insights_enabled` | `bool`        | no       | `false`        | Enable Performance Insights                    |
| `db_name`                      | `string`      | no       | `"app"`        | Database name to create                        |
| `kms_key_id`                   | `string`      | no       | `null`         | KMS key ID for encryption (null = aws/rds)     |
| `log_exports`                  | `list(string)`| no       | `["postgresql"]`| Log types to export to CloudWatch             |
| `tags`                         | `map(string)` | no       | `{}`           | Additional tags                                |

### Output Values

| Output                  | Type     | Description                                     |
|-------------------------|----------|-------------------------------------------------|
| `db_instance_address`   | `string` | RDS instance hostname                           |
| `db_instance_endpoint`  | `string` | RDS instance endpoint (host:port)               |
| `db_instance_arn`       | `string` | RDS instance ARN                                |
| `db_instance_id`        | `string` | RDS instance identifier                         |
| `db_secret_arn`         | `string` | Secrets Manager secret ARN                      |
| `db_name`               | `string` | Database name                                   |

### Internal Resources

- `terraform-aws-modules/rds/aws` v7.1.0 — RDS instance,
  parameter group, option group
- `random_password` — generate initial DB password
- `aws_secretsmanager_secret` — secret container
- `aws_secretsmanager_secret_version` — initial secret value
  (JSON: `{"username": "...", "password": "...", "host": "...",
  "port": 5432, "dbname": "..."}`)

---

## Module: frontend

**Path**: `iac/modules/frontend/`
**Purpose**: Creates the S3 bucket for static assets and
CloudFront distribution with Origin Access Control.

### Input Variables

| Variable                  | Type          | Required | Default          | Description                                    |
|---------------------------|---------------|----------|------------------|------------------------------------------------|
| `project_name`            | `string`      | yes      | —                | Project name for resource naming               |
| `environment`             | `string`      | yes      | —                | Environment name (dev, qa, prod)               |
| `price_class`             | `string`      | no       | `"PriceClass_100"` | CloudFront price class                      |
| `default_root_object`     | `string`      | no       | `"index.html"`   | Default root object                            |
| `custom_domain`           | `string`      | no       | `null`           | Custom domain for CloudFront                   |
| `acm_certificate_arn`     | `string`      | no       | `null`           | ACM certificate ARN (us-east-1)                |
| `enable_logging`          | `bool`        | no       | `false`          | Enable CloudFront access logging               |
| `tags`                    | `map(string)` | no       | `{}`             | Additional tags                                |

### Output Values

| Output                            | Type     | Description                                    |
|-----------------------------------|----------|------------------------------------------------|
| `s3_bucket_arn`                   | `string` | S3 bucket ARN                                  |
| `s3_bucket_name`                  | `string` | S3 bucket name                                 |
| `s3_bucket_regional_domain_name`  | `string` | S3 bucket regional domain name                 |
| `cloudfront_distribution_id`      | `string` | CloudFront distribution ID                     |
| `cloudfront_distribution_arn`     | `string` | CloudFront distribution ARN                    |
| `cloudfront_distribution_domain`  | `string` | CloudFront distribution domain name            |
| `cloudfront_oac_id`               | `string` | Origin Access Control ID                       |

### Internal Resources

- `terraform-aws-modules/s3-bucket/aws` v5.10.0 — S3 bucket
  with versioning, encryption, public access blocked
- `terraform-aws-modules/cloudfront/aws` v6.4.0 — CloudFront
  distribution with S3 origin
- `aws_cloudfront_origin_access_control` — OAC for S3 access
- `aws_s3_bucket_policy` — bucket policy granting CloudFront
  OAC read access

---

## Module: monitoring

**Path**: `iac/modules/monitoring/`
**Purpose**: Creates CloudWatch log groups, metric alarms,
and a dashboard for the entire stack.

### Input Variables

| Variable                      | Type          | Required | Default  | Description                                    |
|-------------------------------|---------------|----------|----------|------------------------------------------------|
| `project_name`                | `string`      | yes      | —        | Project name for resource naming               |
| `environment`                 | `string`      | yes      | —        | Environment name (dev, qa, prod)               |
| `beanstalk_environment_name`  | `string`      | yes      | —        | Beanstalk environment name for metrics         |
| `autoscaling_group_name`      | `string`      | yes      | —        | ASG name for EC2 metrics                       |
| `db_instance_id`              | `string`      | yes      | —        | RDS instance identifier for metrics            |
| `cloudfront_distribution_id`  | `string`      | yes      | —        | CloudFront distribution ID for metrics         |
| `log_retention_days`          | `number`      | no       | `30`     | CloudWatch Logs retention period               |
| `enable_enhanced_alarms`      | `bool`        | no       | `false`  | Enable additional qa/prod alarms               |
| `alarm_sns_topic_arn`         | `string`      | no       | `null`   | SNS topic ARN for alarm notifications          |
| `tags`                        | `map(string)` | no       | `{}`     | Additional tags                                |

### Output Values

| Output                   | Type            | Description                                |
|--------------------------|-----------------|--------------------------------------------|
| `dashboard_arn`          | `string`        | CloudWatch dashboard ARN                   |
| `log_group_arns`         | `list(string)`  | List of all created log group ARNs         |
| `alarm_arns`             | `list(string)`  | List of all created alarm ARNs             |

### Internal Resources

- `aws_cloudwatch_log_group` × 3+ — application, web server,
  RDS log groups (30-day retention)
- `aws_cloudwatch_metric_alarm` × 4-8 — CPU, health,
  connections, memory, storage, error rate alarms
- `aws_cloudwatch_dashboard` — combined dashboard with widgets
  for all three tiers
- `aws_sns_topic` (conditional) — notification topic if not
  provided externally

---

## Environment Root Module Structure

Each environment (`iac/environments/{env}/main.tf`) calls
all five modules in sequence:

```hcl
module "networking" {
  source = "../../modules/networking"
  # ... environment-specific values
}

module "database" {
  source     = "../../modules/database"
  depends_on = [module.networking]
  # ... uses networking outputs
}

module "beanstalk" {
  source     = "../../modules/beanstalk"
  depends_on = [module.networking, module.database]
  # ... uses networking + database outputs
}

module "frontend" {
  source     = "../../modules/frontend"
  depends_on = [module.networking]
  # ... environment-specific values
}

module "monitoring" {
  source     = "../../modules/monitoring"
  depends_on = [module.beanstalk, module.database, module.frontend]
  # ... uses all module outputs
}
```

### Variable Precedence

Environment-specific values are set in `terraform.tfvars` per
environment. Module defaults are designed to match dev
requirements, so dev needs minimal overrides while qa and prod
override sizing, scaling, and HA settings.
