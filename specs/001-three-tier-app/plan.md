# Architecture Plan: Three-Tier Application Infrastructure

**Branch**: `001-three-tier-app` | **Date**: 2026-02-20 | **Spec**: `specs/001-three-tier-app/spec.md`
**Input**: Infrastructure specification from `/specs/001-three-tier-app/spec.md`

**Note**: This plan has been enriched with deep research. See companion documents:
- `research.md` — Technology decisions, module research, Well-Architected mapping
- `architecture.md` — Detailed infrastructure architecture design
- `modules.md` — Module specifications with inputs/outputs
- `quickstart.md` — Provisioning guide and commands

## Summary

Three-tier web application infrastructure on AWS serving a static frontend (S3 + CloudFront), Node.js backend (Elastic Beanstalk), and PostgreSQL database (RDS) across three isolated environments (dev, qa, prod). Infrastructure is defined in Terraform with directory-based environment isolation, reusable modules, and S3/DynamoDB state backend.

## Technical Context

**Cloud Provider**: AWS
**IaC Tool**: Terraform >= 1.12
**Provider Versions**: AWS Provider >= 5.0, < 6.0
**Module Versions**:
- `terraform-aws-modules/vpc/aws` = 6.6.0
- `terraform-aws-modules/rds/aws` = 7.1.0
- `terraform-aws-modules/s3-bucket/aws` = 5.10.0
- `terraform-aws-modules/cloudfront/aws` = 6.4.0

**Curated Modules**: terraform-aws-modules (VPC, RDS, S3, CloudFront)
**State Backend**: AWS S3 + DynamoDB (bootstrapped via `iac/common/`)
**Environment Strategy**: Directory-based isolation (`iac/environments/{dev,qa,prod}/`)
**Testing**: terraform validate + manual verification per environment
**Security Scanning**: Checkov (static analysis before apply)
**Cost Estimation**: Manual estimates (dev ~$100, qa ~$300, prod ~$1,200/month)
**Target Environments**: dev, qa, prod

## Principles Check

| # | Principle | Status | How Satisfied |
|---|-----------|--------|---------------|
| A1 | Design for Simplicity | SATISFIED | Managed services (Beanstalk, RDS, CloudFront) reduce operational complexity. Five focused modules with clear boundaries. |
| A2 | Secure by Default | SATISFIED | Three-tier network segmentation, encryption at rest and in transit, least-privilege IAM, Secrets Manager for credentials. |
| A3 | Instrument for Observability | SATISFIED | CloudWatch logs (30-day retention), metric alarms for all tiers, per-environment dashboards. |
| A4 | Establish Resource Identity | SATISFIED | Consistent `{project}-{env}-{resource}` naming convention. Mandatory tags: Environment, Project, ManagedBy. |
| C1 | Leverage Verified Modules | SATISFIED | Four terraform-aws-modules (VPC, RDS, S3, CloudFront) with exact version pins. Direct resources only where no suitable module exists. |
| C2 | Validate Before Deployment | SATISFIED | Workflow: `fmt` -> `validate` -> Checkov scan -> `plan` -> review -> `apply`. |
| C3 | Write Secure Code by Default | SATISFIED | S3 public access blocked, RDS encryption enabled, security groups deny by default, OAC for CloudFront. |
| C4 | Manage State with Care | SATISFIED | S3 + DynamoDB backend, versioning enabled, separate state keys per environment, local state only for bootstrap. |
| I1 | Progressive Complexity | SATISFIED | Dev uses SingleInstance Beanstalk (no ALB), minimal RDS. Prod adds Multi-AZ, auto-scaling, enhanced monitoring. |
| I2 | Environment-Appropriate Isolation | SATISFIED | Separate VPCs, separate state files, separate CIDR ranges. No shared resources between environments. |
| I3 | Production Readiness | SATISFIED | Multi-AZ RDS, 2+ Beanstalk instances, rolling deployments, deletion protection, enhanced health reporting. |

## Infrastructure Architecture

### Frontend Tier

- **S3 Bucket**: Static asset hosting with versioning, AES-256 encryption, all public access blocked
- **CloudFront Distribution**: Global CDN with Origin Access Control (OAC), redirect-to-https, custom error responses for SPA routing
- **Module**: `terraform-aws-modules/s3-bucket/aws` v5.10.0 + `terraform-aws-modules/cloudfront/aws` v6.4.0

### Backend Tier

- **Elastic Beanstalk**: Node.js 20 on Amazon Linux 2023
  - Dev: SingleInstance (no ALB, t3.micro)
  - QA: LoadBalanced (t3.small, 1-2 instances)
  - Prod: LoadBalanced (t3.medium, 2-10 instances, rolling with batch deployment)
- **IAM**: Instance profile with scoped policies (CloudWatch, Secrets Manager, SSM, S3 read)
- **Implementation**: Direct provider resources (`aws_elastic_beanstalk_application`, `aws_elastic_beanstalk_environment`)

### Database Tier

- **RDS PostgreSQL 16.x**: Managed PostgreSQL with automated backups
  - Dev: db.t3.micro, 20 GB gp3, single-AZ
  - QA: db.t3.small, 50 GB gp3, single-AZ, Performance Insights
  - Prod: db.t3.medium, 100 GB gp3, Multi-AZ, Performance Insights, deletion protection
- **Secrets Manager**: Database credentials stored and accessed via IAM
- **Module**: `terraform-aws-modules/rds/aws` v7.1.0

### Networking

- **VPC per environment**: /16 CIDR, 3-tier subnets across 2 AZs
  - Public: ALB + NAT Gateway
  - Private: Beanstalk EC2 instances
  - Database: RDS (no internet route)
- **NAT Gateway**: Single in dev/qa, dual (per-AZ) in prod
- **Security Groups**: Whitelist-based, tier-to-tier only
- **Module**: `terraform-aws-modules/vpc/aws` v6.6.0

### Monitoring

- **CloudWatch Logs**: Application, web server, RDS logs (30-day retention, delete after)
- **CloudWatch Alarms**: CPU, health, connections, memory, storage, error rates
- **CloudWatch Dashboard**: Per-environment combined dashboard for all tiers
- **Implementation**: Direct provider resources (custom module)

### State Management

- **Bootstrap** (`iac/common/`): S3 bucket + DynamoDB table, local state
- **Environment state**: S3 backend with key `{env}/terraform.tfstate`, DynamoDB locking
- **Isolation**: Each environment is an independent Terraform root module with its own backend config

## Environment Configuration

| Resource            | Dev                  | QA                   | Prod                        |
|---------------------|----------------------|----------------------|-----------------------------|
| VPC CIDR            | 10.0.0.0/16          | 10.1.0.0/16          | 10.2.0.0/16                 |
| NAT Gateway         | 1 (single)           | 1 (single)           | 2 (per AZ)                  |
| Beanstalk Type      | SingleInstance       | LoadBalanced         | LoadBalanced                |
| EC2 Instance        | t3.micro x 1         | t3.small x 1-2       | t3.medium x 2-10            |
| RDS Instance        | db.t3.micro          | db.t3.small          | db.t3.medium                |
| RDS Storage         | 20 GB gp3            | 50 GB gp3            | 100 GB gp3                 |
| RDS Multi-AZ        | No                   | No                   | Yes                         |
| RDS Perf Insights   | No                   | Yes                  | Yes                         |
| CloudFront Class    | PriceClass_100       | PriceClass_100       | PriceClass_200              |
| Health Reporting    | Basic                | Enhanced             | Enhanced                    |
| Deployment Policy   | AllAtOnce            | Rolling              | Rolling with batch          |
| Est. Monthly Cost   | ~$80-120             | ~$250-350            | ~$800-1,500                 |

## Project Structure

```
iac/
├── common/                      # Bootstrap: S3 + DynamoDB state backend
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── providers.tf             # Local state only
│   └── terraform.tfvars
│
├── modules/
│   ├── networking/              # VPC, subnets, NAT, security groups
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── beanstalk/               # EB app + environment + IAM
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── database/                # RDS PostgreSQL + Secrets Manager
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── frontend/                # S3 + CloudFront + OAC
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── monitoring/              # CloudWatch logs, alarms, dashboard
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
│
├── environments/
│   ├── dev/
│   │   ├── main.tf              # Module calls with dev values
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   ├── providers.tf
│   │   ├── backend.tf
│   │   └── terraform.tfvars
│   ├── qa/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   ├── providers.tf
│   │   ├── backend.tf
│   │   └── terraform.tfvars
│   └── prod/
│       ├── main.tf
│       ├── variables.tf
│       ├── outputs.tf
│       ├── providers.tf
│       ├── backend.tf
│       └── terraform.tfvars
```

## Key Decisions and Trade-offs

1. **Elastic Beanstalk over ECS/Fargate**: Simpler operational model for Node.js with built-in deployment, health monitoring, and auto-scaling. Trade-off: less container-native flexibility.

2. **Directory-based isolation over workspaces**: Each environment is a separate root module. Prevents accidental cross-environment changes. Trade-off: some code duplication in environment directories (mitigated by shared modules).

3. **Single NAT Gateway in dev/qa**: Saves ~$32/month per extra NAT Gateway. Trade-off: single point of failure for outbound internet, acceptable in non-production.

4. **1-day backup retention**: Per user clarification. Meets cost targets. Trade-off: limited point-in-time recovery window.

5. **CloudFront OAC over OAI**: Modern approach supporting SSE-KMS and current AWS best practice. No trade-off - OAI is deprecated.

6. **gp3 over gp2 storage**: Better price/performance with consistent baseline IOPS. No trade-off - gp3 is the current generation.

## Risks and Mitigations

| Risk | Impact | Mitigation |
|------|--------|------------|
| Beanstalk platform EOL | Medium | Pin solution stack version, monitor AWS deprecation notices, plan annual platform updates |
| NAT Gateway failure (dev/qa) | Low | Single NAT acceptable for non-prod; production uses dual NAT |
| State backend corruption | High | S3 versioning enabled; DynamoDB locking prevents concurrent writes |
| RDS credential exposure | High | Secrets Manager with IAM-based access; no credentials in environment variables or state |
| CloudFront cache serving stale content | Medium | Cache invalidation in deployment pipeline; versioned asset filenames recommended |

## Implementation Sequence

1. **Bootstrap** (`iac/common/`): S3 + DynamoDB state backend
2. **Modules**: networking -> database -> beanstalk -> frontend -> monitoring
3. **Dev environment**: First full deployment, validate all modules
4. **QA environment**: Scaled-up configuration, integration testing
5. **Prod environment**: Full HA configuration, security hardened

## Next Steps

Run `/iac.tasks` to generate the implementation task breakdown with concrete Terraform code for each module and environment.
