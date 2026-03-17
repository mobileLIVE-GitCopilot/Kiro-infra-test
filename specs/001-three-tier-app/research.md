# Research: Three-Tier Application Infrastructure

**Branch**: `001-three-tier-app`
**Date**: 2026-02-20
**Purpose**: Consolidated technology research for architecture
enrichment

## Technology Decisions

### Cloud Provider: AWS

**Decision**: Amazon Web Services (AWS)
**Rationale**: User-specified. AWS provides mature managed
services for all three tiers (S3/CloudFront, Elastic Beanstalk,
RDS PostgreSQL) with extensive Terraform community module
support.
**Alternatives considered**:
- Azure: App Service + Azure Database for PostgreSQL + CDN.
  Comparable capability but user specified AWS.
- GCP: Cloud Run + Cloud SQL + Cloud CDN. Strong but different
  operational model.

### IaC Tool: Terraform >= 1.12

**Decision**: Terraform with AWS Provider >= 5.0, < 6.0
**Rationale**: User-specified. Terraform is the industry
standard for multi-environment AWS infrastructure. The AWS
provider v5.x is the current stable major version with broad
resource coverage including Elastic Beanstalk, RDS, S3,
CloudFront, and CloudWatch.
**Alternatives considered**:
- Pulumi: Programmatic approach using TypeScript/Python. More
  flexible but smaller community for AWS patterns.
- CloudFormation: AWS-native but lacks cross-provider support,
  weaker module ecosystem, more verbose.

## AWS Well-Architected Framework Mapping

### Operational Excellence

**Applicable components**: All tiers, monitoring, deployment
**Best practices applied**:
- Elastic Beanstalk provides managed deployments with
  rolling updates and health monitoring, reducing operational
  burden.
- CloudWatch centralized logging and dashboards enable
  operational visibility across all tiers.
- Infrastructure as Code (Terraform) ensures repeatable,
  version-controlled deployments.
- Directory-based environment isolation enables safe
  promotion (dev → qa → prod).

### Security

**Applicable components**: VPC, IAM, RDS, S3, Secrets Manager
**Best practices applied**:
- Three-tier network segmentation: public subnets (ALB only),
  private subnets (Beanstalk EC2), database subnets (RDS).
- Security groups enforce least-privilege network access
  between tiers.
- IAM roles scoped per-tier with no wildcard permissions in
  production.
- Encryption at rest (RDS, S3) and in transit (TLS 1.2+
  everywhere).
- AWS Secrets Manager for database credentials with 90-day
  rotation in production.
- CloudFront Origin Access Control (OAC) prevents direct S3
  bucket access.

### Reliability

**Applicable components**: RDS, Beanstalk, CloudFront, VPC
**Best practices applied**:
- Multi-AZ RDS in production for automatic database failover
  (99.95% SLA alignment).
- Beanstalk auto-scaling across two AZs in production (min 2,
  max 10) for compute redundancy.
- CloudFront edge caching provides frontend resilience
  independent of origin availability.
- NAT Gateway provides outbound internet for backend
  third-party API calls.
- Automated daily backups with 1-day retention; point-in-time
  recovery in production.

### Performance Efficiency

**Applicable components**: CloudFront, Beanstalk, RDS
**Best practices applied**:
- CloudFront edge caching serves static assets with p95 < 50ms
  latency globally.
- Beanstalk auto-scaling responds to CPU utilization (scale
  out at 70%, in at 30%) for right-sized compute.
- RDS gp3 storage provides consistent IOPS without provisioned
  capacity overhead.
- RDS Performance Insights (qa/prod) enables query-level
  performance monitoring.
- Instance type progression (t3.micro → t3.small → t3.medium)
  matches environment load requirements.

### Cost Optimization

**Applicable components**: All tiers, all environments
**Best practices applied**:
- Dev: single-instance Beanstalk (no ALB cost), db.t3.micro
  RDS, single NAT Gateway. Estimated < $100/month.
- QA: reduced-scale production mirror. Estimated ~$300/month.
- Prod: right-sized with auto-scaling. Estimated $800-1,500.
- S3 lifecycle rules delete non-current versions after 30 days.
- CloudWatch logs auto-delete after 30 days (no archival).
- Reserved capacity recommended for production baseline after
  traffic patterns stabilize.

### Sustainability

**Applicable components**: Compute, storage
**Best practices applied**:
- Auto-scaling ensures compute resources match demand (no
  idle over-provisioning).
- gp3 storage is more energy-efficient than provisioned IOPS.
- CloudFront caching reduces origin compute requirements.

## Curated Module Research

### terraform-aws-modules/vpc/aws

**Version**: 6.6.0
**Usage**: PRIMARY module for VPC creation in all environments.
Handles VPC, subnets (public, private, database), Internet
Gateway, NAT Gateway, route tables, and network ACLs.
**Rationale**: Most widely used AWS VPC module on the Terraform
Registry. Handles complex subnet configurations, NAT Gateway
placement, and route table associations with simple variable
inputs.
**Key variables**: `cidr`, `azs`, `public_subnets`,
`private_subnets`, `database_subnets`, `enable_nat_gateway`,
`single_nat_gateway`, `enable_dns_hostnames`, `tags`
**Key outputs**: `vpc_id`, `private_subnets`, `public_subnets`,
`database_subnets`, `database_subnet_group_name`
**Version pin**: `= 6.6.0` for qa/prod, `~> 6.6` for dev

### terraform-aws-modules/rds/aws

**Version**: 7.1.0
**Usage**: PRIMARY module for RDS PostgreSQL in all environments.
Handles DB instance, subnet group, parameter group, option
group, and CloudWatch log exports.
**Rationale**: Comprehensive RDS module supporting all
configuration patterns including Multi-AZ, encryption,
Performance Insights, and automated backups.
**Key variables**: `identifier`, `engine`, `engine_version`,
`instance_class`, `allocated_storage`, `storage_type`,
`storage_encrypted`, `multi_az`, `db_subnet_group_name`,
`vpc_security_group_ids`, `backup_retention_period`,
`performance_insights_enabled`
**Key outputs**: `db_instance_address`,
`db_instance_endpoint`, `db_instance_arn`,
`db_instance_cloudwatch_log_groups`
**Version pin**: `= 7.1.0` for qa/prod, `~> 7.1` for dev

### terraform-aws-modules/s3-bucket/aws

**Version**: 5.10.0
**Usage**: PRIMARY module for S3 buckets (frontend assets,
CloudFront logs, state backend). Handles bucket creation,
versioning, encryption, lifecycle rules, and bucket policies.
**Rationale**: Simplifies S3 bucket creation with secure
defaults (block public access, encryption) reducing
misconfiguration risk.
**Key variables**: `bucket`, `acl`, `versioning`,
`server_side_encryption_configuration`, `lifecycle_rule`,
`block_public_acls`, `block_public_policy`,
`attach_deny_insecure_transport_policy`
**Key outputs**: `s3_bucket_arn`,
`s3_bucket_bucket_domain_name`,
`s3_bucket_bucket_regional_domain_name`,
`s3_bucket_hosted_zone_id`
**Version pin**: `= 5.10.0` for qa/prod, `~> 5.10` for dev

### terraform-aws-modules/cloudfront/aws

**Version**: 6.4.0
**Usage**: PRIMARY module for CloudFront distribution serving
the static frontend from S3 origin.
**Rationale**: Handles CloudFront distribution, origin
configuration, cache behaviors, and OAC with clean variable
interfaces.
**Key variables**: `aliases`, `comment`,
`default_cache_behavior`, `default_root_object`,
`custom_error_response`, `origin`, `viewer_certificate`,
`web_acl_id`
**Key outputs**: `cloudfront_distribution_arn`,
`cloudfront_distribution_domain_name`,
`cloudfront_distribution_hosted_zone_id`
**Version pin**: `= 6.4.0` for qa/prod, `~> 6.4` for dev

### Direct Resources (No Curated Module)

**Elastic Beanstalk**: `aws_elastic_beanstalk_application` +
`aws_elastic_beanstalk_environment`. No widely adopted
terraform-aws-modules equivalent exists. Direct resources
are appropriate here because Beanstalk configuration is
highly environment-specific (solution stack, scaling,
instance profile) and a custom module wrapping these
resources provides better control.

**AWS Secrets Manager**: `aws_secretsmanager_secret` +
`aws_secretsmanager_secret_version`. Simple resources that
don't benefit from module abstraction. Direct usage is
cleaner for single-secret definitions.

**CloudWatch**: `aws_cloudwatch_log_group`,
`aws_cloudwatch_dashboard`, `aws_cloudwatch_metric_alarm`.
Custom monitoring module wrapping these resources is
preferred over a curated module because alarm configurations
are tightly coupled to the specific three-tier architecture
metrics.

**Route 53**: `aws_route53_zone`, `aws_route53_record`.
Simple DNS resources; direct usage is appropriate.

**ACM**: `aws_acm_certificate`,
`aws_acm_certificate_validation`. Simple certificate
resources; direct usage is appropriate.

**IAM**: `aws_iam_role`, `aws_iam_role_policy_attachment`,
`aws_iam_instance_profile`. Direct resources allow precise
policy scoping per-tier without module overhead.

## Best Practices & Patterns

### Three-Tier Web Application Pattern on AWS

1. **Frontend**: S3 + CloudFront is the canonical AWS pattern
   for static hosting. OAC (not legacy OAI) is the current
   best practice for restricting S3 access to CloudFront.
2. **Backend**: Elastic Beanstalk abstracts EC2 + ALB + Auto
   Scaling Group management. Node.js platform on Amazon
   Linux 2023 is current.
3. **Database**: RDS PostgreSQL with Multi-AZ is the standard
   managed PostgreSQL offering. gp3 is preferred over gp2
   for consistent IOPS pricing.
4. **State**: S3 + DynamoDB is the most common Terraform state
   backend. DynamoDB provides state locking.

### Environment Isolation Pattern

Directory-based isolation (`environments/{env}/`) with shared
modules (`modules/`) is the recommended pattern for 3+
environments. Each environment directory is an independent
Terraform root module with its own backend configuration.
This provides:
- Complete state isolation (separate S3 keys)
- Independent deployment lifecycles
- No risk of accidental cross-environment changes
- Shared module code eliminates drift

### Key Pitfalls to Avoid

- **Beanstalk managed resources**: Beanstalk creates its own
  ALB, security groups, and Auto Scaling Group. Do NOT create
  separate `aws_lb` or `aws_autoscaling_group` resources for
  the backend tier—they'll conflict.
- **CloudFront OAC vs OAI**: Use Origin Access Control (OAC),
  not the legacy Origin Access Identity (OAI). OAC supports
  SSE-KMS and is the current AWS recommendation.
- **RDS deletion protection**: Enable in production but
  disable in dev/qa to allow clean teardown.
- **NAT Gateway cost**: ~$32/month per NAT Gateway plus data
  processing. Use single NAT Gateway in non-production.
- **S3 bucket naming**: Globally unique. Use
  `{project}-{env}-{purpose}` pattern.
- **State backend bootstrap**: The S3 bucket and DynamoDB table
  for state storage must be created before other environments
  can use them. Bootstrap via `common/` directory.

## References

- [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html)
- [terraform-aws-modules/vpc/aws v6.6.0](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws/6.6.0)
- [terraform-aws-modules/rds/aws v7.1.0](https://registry.terraform.io/modules/terraform-aws-modules/rds/aws/7.1.0)
- [terraform-aws-modules/s3-bucket/aws v5.10.0](https://registry.terraform.io/modules/terraform-aws-modules/s3-bucket/aws/5.10.0)
- [terraform-aws-modules/cloudfront/aws v6.4.0](https://registry.terraform.io/modules/terraform-aws-modules/cloudfront/aws/6.4.0)
- [AWS Elastic Beanstalk Node.js Platform](https://docs.aws.amazon.com/elasticbeanstalk/latest/dg/create_deploy_nodejs.html)
- [AWS RDS PostgreSQL](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/CHAP_PostgreSQL.html)
- [CloudFront Origin Access Control](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html)
- [Terraform S3 Backend](https://developer.hashicorp.com/terraform/language/backend/s3)
