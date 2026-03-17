# Tasks: Three-Tier Application Infrastructure

**Input**: Design documents from `/specs/001-three-tier-app/`
**Prerequisites**: plan.md (required), spec.md (required), research.md, architecture.md, modules.md, quickstart.md

**Organization**: Tasks grouped by infrastructure tier following dependency hierarchy (Foundation → Network → Compute/Data → Application)

## Format: `[ID] [P?] Description`

- **[ID]**: Sequential task number (T001, T002, T003...)
- **[P]**: Can run in parallel (different files, no dependencies) - optional
- **Description**: Clear action with exact file path included

Tasks are organized by infrastructure tier in the phase structure below.

## Path Conventions

- **IaC files**: `iac/` at repository root
- **Common (bootstrap)**: `iac/common/*.tf`
- **Modules**: `iac/modules/{networking,beanstalk,database,frontend,monitoring}/*.tf`
- **Environments**: `iac/environments/{dev,qa,prod}/*.tf`

---

## Phase 1: Setup

**Purpose**: IaC project initialization, directory structure, and state backend bootstrap

- [x] T001 Create `iac/` directory structure per plan.md: `iac/common/`, `iac/modules/{networking,beanstalk,database,frontend,monitoring}/`, `iac/environments/{dev,qa,prod}/`
- [x] T002 [P] Configure AWS provider and local backend in `iac/common/providers.tf` (AWS provider >= 5.0, < 6.0, Terraform >= 1.12, no remote backend — local state only)
- [x] T003 [P] Define common variables in `iac/common/variables.tf` (project_name default "threetier", aws_region default "us-east-1")
- [x] T004 [P] Create S3 state bucket and DynamoDB lock table in `iac/common/main.tf` (S3 bucket: `{project_name}-terraform-state` with versioning, AES-256 encryption, block all public access; DynamoDB table: `{project_name}-terraform-locks` with PAY_PER_REQUEST billing mode, partition key `LockID` String)
- [x] T005 [P] Define outputs in `iac/common/outputs.tf` (state_bucket_name, state_bucket_arn, dynamodb_table_name)
- [x] T006 [P] Create `iac/common/terraform.tfvars` with project_name and aws_region values
- [x] T007 Run `terraform init` in `iac/common/` to initialize local backend
- [x] T008 Run `terraform validate` in `iac/common/` — setup checkpoint

**Checkpoint**: State backend bootstrap ready. Environments can now reference S3 backend.

---

## Phase 2: Network Tier (networking module)

**Purpose**: VPC, subnets, NAT Gateway, and security groups — prerequisite for all compute/data resources

**⚠️ CRITICAL**: Network tier MUST complete before compute resources can be provisioned

- [x] T009 Create networking module variables in `iac/modules/networking/variables.tf` per modules.md: project_name (string, required), environment (string, required), vpc_cidr (string, required), availability_zones (list(string), required), public_subnet_cidrs (list(string), required), private_subnet_cidrs (list(string), required), database_subnet_cidrs (list(string), required), single_nat_gateway (bool, default true), enable_dns_hostnames (bool, default true), tags (map(string), default {})
- [x] T010 Create networking module main resources in `iac/modules/networking/main.tf`: use `terraform-aws-modules/vpc/aws` v6.6.0 for VPC with 3-tier subnets (public, private, database) across 2 AZs, NAT Gateway (single_nat_gateway var), DNS hostnames enabled, create_database_subnet_group = true; create 3 `aws_security_group` resources (ALB SG: ingress 80/443 from 0.0.0.0/0; Backend SG: ingress 80/443 from ALB SG, egress 5432 to DB SG + 443 to 0.0.0.0/0; Database SG: ingress 5432 from Backend SG only) per architecture.md security group table
- [x] T011 Create networking module outputs in `iac/modules/networking/outputs.tf`: vpc_id, public_subnet_ids, private_subnet_ids, database_subnet_ids, database_subnet_group_name, alb_security_group_id, backend_security_group_id, database_security_group_id
- [x] T012 Run `terraform validate` from any environment directory referencing the module — network module checkpoint

**Checkpoint**: Networking module complete — compute and data modules can now be built.

---

## Phase 3: Compute & Data Tier (database, beanstalk, frontend modules)

**Purpose**: RDS PostgreSQL, Elastic Beanstalk, S3 + CloudFront modules

**Dependencies**: Requires networking module (Phase 2) to be complete

### 3A: Database Module

- [x] T013 Create database module variables in `iac/modules/database/variables.tf` per modules.md: project_name, environment, vpc_id, database_subnet_group_name, database_security_group_id (all required); engine_version (default "16.4"), instance_class (default "db.t3.micro"), allocated_storage (default 20), max_allocated_storage (default 50), multi_az (default false), backup_retention_period (default 1), deletion_protection (default false), skip_final_snapshot (default true), performance_insights_enabled (default false), db_name (default "app"), kms_key_id (default null), log_exports (default ["postgresql"]), tags (default {})
- [x] T014 Create database module main resources in `iac/modules/database/main.tf`: use `random_password` for initial DB password (length 24, special true); use `terraform-aws-modules/rds/aws` v7.1.0 for RDS PostgreSQL (engine "postgres", family "postgres16", storage_type "gp3", storage_encrypted true, create_db_subnet_group false — use subnet group from networking, vpc_security_group_ids from networking, backup, deletion_protection, performance_insights, log exports per variables); create `aws_secretsmanager_secret` named `{project}/{env}/rds-credentials`; create `aws_secretsmanager_secret_version` with JSON value containing username, password, host (from RDS output), port 5432, dbname
- [x] T015 Create database module outputs in `iac/modules/database/outputs.tf`: db_instance_address, db_instance_endpoint, db_instance_arn, db_instance_id, db_secret_arn, db_name

### 3B: Beanstalk Module

- [x] T016 [P] Create beanstalk module variables in `iac/modules/beanstalk/variables.tf` per modules.md: project_name, environment, vpc_id, private_subnet_ids, public_subnet_ids, backend_security_group_id, alb_security_group_id, db_secret_arn, db_host (all required); instance_type (default "t3.micro"), min_instances (default 1), max_instances (default 1), environment_type (default "SingleInstance"), solution_stack_name (default latest Node.js 20 on AL2023), deployment_policy (default "AllAtOnce"), health_reporting (default "basic"), db_name (default "app"), node_env (default "development"), log_level (default "info"), root_volume_size (default 10), tags (default {})
- [x] T017 [P] Create beanstalk module main resources in `iac/modules/beanstalk/main.tf`: create `aws_iam_role` for EC2 instance (assume role policy for ec2.amazonaws.com); create `aws_iam_instance_profile`; attach managed policies (AWSElasticBeanstalkWebTier, CloudWatchLogsFullAccess, SecretsManagerReadWrite, AmazonSSMManagedInstanceCore); create `aws_iam_role` for Beanstalk service role with AWSElasticBeanstalkEnhancedHealth and AWSElasticBeanstalkManagedUpdatesCustomerRolePolicy; create `aws_elastic_beanstalk_application`; create `aws_elastic_beanstalk_environment` with option settings per architecture.md: VPC (vpc_id, subnets, ELBSubnets), instances (InstanceType, SecurityGroups), auto-scaling (MinSize, MaxSize), launch config (IamInstanceProfile, RootVolumeType gp3, RootVolumeSize), deployment (DeploymentPolicy, BatchSize), environment variables (NODE_ENV, DB_HOST, DB_PORT, DB_NAME, DB_SECRET_ARN, LOG_LEVEL), CloudWatch logs (StreamLogs true, RetentionInDays 30)
- [x] T018 [P] Create beanstalk module outputs in `iac/modules/beanstalk/outputs.tf`: application_name, environment_name, environment_id, environment_cname, endpoint_url, autoscaling_group_name, instance_profile_arn

### 3C: Frontend Module

- [x] T019 [P] Create frontend module variables in `iac/modules/frontend/variables.tf` per modules.md: project_name, environment (required); price_class (default "PriceClass_100"), default_root_object (default "index.html"), custom_domain (default null), acm_certificate_arn (default null), enable_logging (default false), tags (default {})
- [x] T020 [P] Create frontend module main resources in `iac/modules/frontend/main.tf`: use `terraform-aws-modules/s3-bucket/aws` v5.10.0 for frontend bucket (bucket name `{project}-{env}-frontend`, versioning enabled, AES-256 encryption, block all public access, attach_deny_insecure_transport_policy true, lifecycle rule to delete noncurrent versions after 30 days); create `aws_cloudfront_origin_access_control` for S3; use `terraform-aws-modules/cloudfront/aws` v6.4.0 for distribution (S3 origin with OAC, default_root_object "index.html", viewer_protocol_policy redirect-to-https, custom_error_response for 403→/index.html 200 and 404→/index.html 200 for SPA routing, price_class from variable, optional aliases and viewer_certificate if custom_domain provided); create `aws_s3_bucket_policy` granting CloudFront OAC read access to S3 bucket
- [x] T021 [P] Create frontend module outputs in `iac/modules/frontend/outputs.tf`: s3_bucket_arn, s3_bucket_name, s3_bucket_regional_domain_name, cloudfront_distribution_id, cloudfront_distribution_arn, cloudfront_distribution_domain, cloudfront_oac_id

- [x] T022 Run `terraform validate` — compute & data modules checkpoint

**Checkpoint**: All 4 resource modules (networking, database, beanstalk, frontend) complete.

---

## Phase 4: Application Tier (monitoring module)

**Purpose**: CloudWatch log groups, metric alarms, and dashboards

**Dependencies**: Requires beanstalk, database, and frontend modules (Phase 3) to be complete

- [x] T023 Create monitoring module variables in `iac/modules/monitoring/variables.tf` per modules.md: project_name, environment, beanstalk_environment_name, autoscaling_group_name, db_instance_id, cloudfront_distribution_id (all required); log_retention_days (default 30), enable_enhanced_alarms (default false), alarm_sns_topic_arn (default null), tags (default {})
- [x] T024 Create monitoring module main resources in `iac/modules/monitoring/main.tf`: create `aws_cloudwatch_log_group` x3 for Beanstalk app logs (`/aws/elasticbeanstalk/{env}/app`), Beanstalk web logs (`/aws/elasticbeanstalk/{env}/web`), RDS logs (`/aws/rds/instance/{identifier}/postgresql`) with retention_in_days from variable; create `aws_cloudwatch_metric_alarm` resources per architecture.md alarm table: backend-cpu-high (CPUUtilization > 80%), backend-unhealthy (EnvironmentHealth Degraded), db-cpu-high (> 80%), db-freeable-memory-low (< 256MB), db-free-storage-low (< 20%); conditionally create enhanced alarms when enable_enhanced_alarms=true: db-connections-high, frontend-5xx-high, frontend-4xx-high; create optional `aws_sns_topic` if alarm_sns_topic_arn is null; create `aws_cloudwatch_dashboard` with JSON body containing widgets for backend metrics (request count, latency p50/p95/p99, error rate, CPU), database metrics (connections, CPU, memory, read/write latency), frontend metrics (request count, cache hit rate, error rates)
- [x] T025 Create monitoring module outputs in `iac/modules/monitoring/outputs.tf`: dashboard_arn, log_group_arns, alarm_arns

- [x] T026 Run `terraform validate` — monitoring module checkpoint

**Checkpoint**: All 5 modules complete. Ready for environment wiring.

---

## Phase 5: Environment Wiring (dev → qa → prod)

**Purpose**: Wire modules into environment root modules with environment-specific values

**Dependencies**: Requires all modules (Phases 2-4) to be complete

### 5A: Dev Environment

- [x] T027 Create dev provider and backend config in `iac/environments/dev/providers.tf` (AWS provider >= 5.0, < 6.0, default_tags with Environment="dev", Project="threetier", ManagedBy="terraform") and `iac/environments/dev/backend.tf` (S3 backend: bucket=`threetier-terraform-state`, key=`dev/terraform.tfstate`, dynamodb_table=`threetier-terraform-locks`, region="us-east-1", encrypt=true)
- [x] T028 [P] Create dev variables in `iac/environments/dev/variables.tf` (project_name, environment, aws_region, vpc_cidr, availability_zones, public_subnet_cidrs, private_subnet_cidrs, database_subnet_cidrs — all with dev defaults or required; plus instance_type, db_instance_class, min_instances, max_instances, multi_az, etc.)
- [x] T029 [P] Create dev tfvars in `iac/environments/dev/terraform.tfvars` per architecture.md: project_name="threetier", environment="dev", aws_region="us-east-1", vpc_cidr="10.0.0.0/16", availability_zones=["us-east-1a","us-east-1b"], public_subnet_cidrs=["10.0.1.0/24","10.0.2.0/24"], private_subnet_cidrs=["10.0.11.0/24","10.0.12.0/24"], database_subnet_cidrs=["10.0.21.0/24","10.0.22.0/24"], instance_type="t3.micro", db_instance_class="db.t3.micro", environment_type="SingleInstance", min_instances=1, max_instances=1, multi_az=false
- [x] T030 Create dev main.tf in `iac/environments/dev/main.tf` calling all 5 modules in order: networking (with dev VPC/subnet CIDRs, single_nat_gateway=true), database (db.t3.micro, 20GB, single-AZ, skip_final_snapshot=true, using networking outputs), beanstalk (SingleInstance, t3.micro, using networking + database outputs), frontend (PriceClass_100, using project/env vars), monitoring (log_retention_days=30, enable_enhanced_alarms=false, using beanstalk + database + frontend outputs)
- [x] T031 Create dev outputs in `iac/environments/dev/outputs.tf` exposing key values: vpc_id, beanstalk_endpoint_url, beanstalk_cname, db_instance_endpoint, cloudfront_domain_name, s3_bucket_name, dashboard_arn
- [x] T032 Run `terraform init` in `iac/environments/dev/` and `terraform validate` — dev environment checkpoint

### 5B: QA Environment

- [x] T033 [P] Create qa provider and backend config in `iac/environments/qa/providers.tf` and `iac/environments/qa/backend.tf` (same structure as dev, key=`qa/terraform.tfstate`, default_tags Environment="qa")
- [x] T034 [P] Create qa variables in `iac/environments/qa/variables.tf` (same variable definitions as dev)
- [x] T035 [P] Create qa tfvars in `iac/environments/qa/terraform.tfvars` per architecture.md: environment="qa", vpc_cidr="10.1.0.0/16", subnets 10.1.x.0/24, instance_type="t3.small", db_instance_class="db.t3.small", allocated_storage=50, max_allocated_storage=100, environment_type="LoadBalanced", min_instances=1, max_instances=2, deployment_policy="Rolling", health_reporting="enhanced", performance_insights_enabled=true, enable_enhanced_alarms=true, enable_logging=true
- [x] T036 [P] Create qa main.tf in `iac/environments/qa/main.tf` calling all 5 modules with qa-specific values (LoadBalanced Beanstalk, t3.small, db.t3.small, Performance Insights enabled, enhanced alarms enabled, CloudFront logging enabled)
- [x] T037 [P] Create qa outputs in `iac/environments/qa/outputs.tf` (same structure as dev)

### 5C: Prod Environment

- [x] T038 [P] Create prod provider and backend config in `iac/environments/prod/providers.tf` and `iac/environments/prod/backend.tf` (key=`prod/terraform.tfstate`, default_tags Environment="prod")
- [x] T039 [P] Create prod variables in `iac/environments/prod/variables.tf` (same variable definitions as dev)
- [x] T040 [P] Create prod tfvars in `iac/environments/prod/terraform.tfvars` per architecture.md: environment="prod", vpc_cidr="10.2.0.0/16", subnets 10.2.x.0/24, instance_type="t3.medium", db_instance_class="db.t3.medium", allocated_storage=100, max_allocated_storage=500, environment_type="LoadBalanced", min_instances=2, max_instances=10, multi_az=true, deletion_protection=true, skip_final_snapshot=false, deployment_policy="RollingWithAdditionalBatch", health_reporting="enhanced", performance_insights_enabled=true, single_nat_gateway=false, enable_enhanced_alarms=true, enable_logging=true, price_class="PriceClass_200"
- [x] T041 [P] Create prod main.tf in `iac/environments/prod/main.tf` calling all 5 modules with prod-specific values (LoadBalanced Beanstalk, t3.medium x 2-10, db.t3.medium Multi-AZ, deletion protection, dual NAT Gateway, PriceClass_200, enhanced alarms)
- [x] T042 [P] Create prod outputs in `iac/environments/prod/outputs.tf` (same structure as dev)

- [x] T043 Run `terraform validate` in `iac/environments/qa/` and `iac/environments/prod/` — all environments checkpoint

**Checkpoint**: All 3 environments wired. Infrastructure code generation complete.

---

## Phase N: Polish & Cross-Cutting Concerns

**Purpose**: Final validation, formatting, security scanning, and documentation

- [x] T044 Run `terraform fmt -recursive` on entire `iac/` directory to format all .tf files
- [x] T045 Run `terraform validate` in all directories: `iac/common/`, `iac/environments/dev/`, `iac/environments/qa/`, `iac/environments/prod/`
- [x] T046 [P] Run Checkov security scan (`checkov -d iac/ --framework terraform`) and resolve any CRITICAL or HIGH findings per spec.md security validation criteria
- [x] T047 [P] Create `iac/README.md` documenting: project overview, directory structure (from plan.md), prerequisites (Terraform >= 1.12, AWS CLI, credentials), provisioning order (common → dev → qa → prod per quickstart.md), module descriptions, environment configuration table, teardown order
- [x] T048 [P] Verify all resources include required tags (Environment, Project, ManagedBy) per spec.md success criteria; add missing tags via module `tags` variable passthrough
- [ ] T049 Run `terraform plan -var-file=terraform.tfvars` in `iac/environments/dev/` to preview dev environment — final validation
- [ ] T050 Run quickstart.md validation: confirm all commands in quickstart.md match actual file paths and terraform commands

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1: Setup**: No dependencies — can start immediately
- **Phase 2: Network Tier**: Depends on Phase 1 directory structure — BLOCKS all compute/data resources
- **Phase 3: Compute & Data Tier**: Depends on Phase 2 networking module — database, beanstalk, frontend modules
- **Phase 4: Application Tier**: Depends on Phase 3 modules — monitoring module needs resource identifiers
- **Phase 5: Environment Wiring**: Depends on Phases 2-4 — all modules must exist before environments reference them
- **Phase N: Polish**: Depends on Phase 5 — all code must exist before formatting/validation

### Infrastructure Module Dependency Graph

```
networking ──┬──► database   ──┬──► monitoring
             │                 │
             ├──► beanstalk  ──┤
             │                 │
             └──► frontend   ──┘
```

### Parallel Opportunities

**Within Phase 1**: T002-T006 can all run in parallel (different files, no dependencies)
**Within Phase 3**: Database (T013-T015), Beanstalk (T016-T018), and Frontend (T019-T021) modules can be built in parallel — they operate on different directories and have no cross-dependencies at definition time (runtime dependencies are handled by environment main.tf)
**Within Phase 5**: QA (T033-T037) and Prod (T038-T042) environments can be built in parallel after Dev is validated
**Within Phase N**: T046-T048 can run in parallel

### Validation Checkpoints

| Checkpoint | After Task | Command | Purpose |
|------------|-----------|---------|---------|
| Setup | T008 | `terraform validate` in `iac/common/` | Verify state backend config |
| Network | T012 | `terraform validate` | Verify networking module syntax |
| Compute & Data | T022 | `terraform validate` | Verify all resource modules |
| Monitoring | T026 | `terraform validate` | Verify monitoring module |
| Dev env | T032 | `terraform init` + `terraform validate` in `iac/environments/dev/` | Verify full module wiring |
| All envs | T043 | `terraform validate` in qa/ and prod/ | Verify all environments |
| Final | T049 | `terraform plan` in dev/ | Full pre-deployment validation |

### Environment Provisioning Order

```
1. iac/common/       → Bootstrap state backend (terraform apply)
2. iac/environments/dev/  → First environment (validate patterns)
3. iac/environments/qa/   → Second environment (integration testing)
4. iac/environments/prod/ → Production (last, after lower-env validation)
```

---

## Notes

- [P] tasks = different files, no dependencies within same tier
- Tasks organized by infrastructure tier following dependency hierarchy
- Run `terraform validate` at tier boundaries to catch syntax errors early
- Run `terraform plan` before marking major tiers complete
- Commit after each phase or logical group of resources
- Stop at checkpoints to validate configuration
- All module variable definitions and resource configurations reference modules.md and architecture.md for exact specifications
- Beanstalk uses direct provider resources (no curated module) per research.md
- CloudFront uses OAC (not legacy OAI) per research.md best practices
