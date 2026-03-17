# Architecture: Three-Tier Application Infrastructure

**Branch**: `001-three-tier-app`
**Date**: 2026-02-20
**Spec**: `specs/001-three-tier-app/spec.md`

---

## 1. Architecture Overview

```
┌─────────────────────────────────────────────────────────┐
│                        Internet                         │
└────────────────────────┬────────────────────────────────┘
                         │
              ┌──────────┴──────────┐
              │                     │
     ┌────────▼────────┐  ┌────────▼────────┐
     │   CloudFront    │  │    Route 53      │
     │  Distribution   │  │   DNS Zones      │
     └────────┬────────┘  └────────┬─────────┘
              │                    │
     ┌────────▼────────┐          │
     │   S3 Bucket     │          │
     │ (Static Assets) │          │
     └─────────────────┘          │
                                  │
┌─────────────────────────────────┼───────────────────────┐
│ VPC (per environment)           │                       │
│                                 │                       │
│  ┌──────────────────────────────┼────────────────────┐  │
│  │ Public Subnets (2 AZs)      │                     │  │
│  │   ┌─────────────────────────▼──────────────────┐  │  │
│  │   │ Application Load Balancer (Beanstalk-mgd)  │  │  │
│  │   └─────────────────────────┬──────────────────┘  │  │
│  │   ┌─────────────────────────┼──────────────────┐  │  │
│  │   │      NAT Gateway        │                  │  │  │
│  │   └─────────────────────────┼──────────────────┘  │  │
│  └─────────────────────────────┼─────────────────────┘  │
│                                │                        │
│  ┌─────────────────────────────┼─────────────────────┐  │
│  │ Private Subnets (2 AZs)    │                      │  │
│  │   ┌─────────────────────────▼──────────────────┐  │  │
│  │   │ Elastic Beanstalk Environment              │  │  │
│  │   │ (EC2 Auto Scaling Group - Node.js 20)      │  │  │
│  │   └─────────────────────────┬──────────────────┘  │  │
│  └─────────────────────────────┼─────────────────────┘  │
│                                │                        │
│  ┌─────────────────────────────┼─────────────────────┐  │
│  │ Database Subnets (2 AZs)   │                      │  │
│  │   ┌─────────────────────────▼──────────────────┐  │  │
│  │   │ RDS PostgreSQL 16.x                        │  │  │
│  │   │ (Multi-AZ in prod, Single-AZ otherwise)    │  │  │
│  │   └────────────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

## 2. Network Architecture

### VPC Design

Each environment gets its own VPC with a `/16` CIDR block and
three subnet tiers across two Availability Zones.

| Component        | Dev             | QA              | Prod            |
|------------------|-----------------|-----------------|-----------------|
| VPC CIDR         | 10.0.0.0/16     | 10.1.0.0/16     | 10.2.0.0/16     |
| Public Subnets   | 10.0.1.0/24, 10.0.2.0/24 | 10.1.1.0/24, 10.1.2.0/24 | 10.2.1.0/24, 10.2.2.0/24 |
| Private Subnets  | 10.0.11.0/24, 10.0.12.0/24 | 10.1.11.0/24, 10.1.12.0/24 | 10.2.11.0/24, 10.2.12.0/24 |
| Database Subnets | 10.0.21.0/24, 10.0.22.0/24 | 10.1.21.0/24, 10.1.22.0/24 | 10.2.21.0/24, 10.2.22.0/24 |
| NAT Gateways     | 1 (single)      | 1 (single)      | 2 (one per AZ)  |
| AZs              | 2               | 2               | 2               |

**Module**: `terraform-aws-modules/vpc/aws` v6.6.0

### Subnet Purpose

- **Public subnets**: Internet Gateway route, hosts the
  Beanstalk-managed ALB and NAT Gateway(s). No application
  workloads run here.
- **Private subnets**: NAT Gateway route for outbound internet.
  Hosts Beanstalk EC2 instances. Receives traffic only from
  ALB via security group rules.
- **Database subnets**: No internet route (fully isolated).
  Hosts RDS instances. Receives traffic only from private
  subnets via security group rules.

### Security Groups

| Security Group | Inbound                                    | Outbound                          |
|----------------|--------------------------------------------|-----------------------------------|
| ALB SG         | 80/tcp from 0.0.0.0/0, 443/tcp from 0.0.0.0/0 | All to Private Subnet SG      |
| Backend SG     | 80/tcp from ALB SG, 443/tcp from ALB SG   | 5432/tcp to DB SG, 443/tcp to 0.0.0.0/0 (NAT) |
| Database SG    | 5432/tcp from Backend SG                   | None                              |

> Note: In dev environment, Beanstalk uses SingleInstance mode
> (no ALB). Backend SG allows direct ingress on port 80/443.

## 3. Compute Architecture (Backend)

### Elastic Beanstalk Configuration

**Platform**: Node.js 20 running on 64bit Amazon Linux 2023

| Setting                     | Dev            | QA             | Prod                |
|-----------------------------|----------------|----------------|---------------------|
| Environment Type            | SingleInstance | LoadBalanced   | LoadBalanced        |
| Instance Type               | t3.micro       | t3.small       | t3.medium           |
| Min Instances               | 1              | 1              | 2                   |
| Max Instances               | 1              | 2              | 10                  |
| Scaling Metric              | N/A            | CPUUtilization | CPUUtilization      |
| Scale Out Threshold         | N/A            | 70%            | 70%                 |
| Scale In Threshold          | N/A            | 30%            | 30%                 |
| Deployment Policy           | AllAtOnce      | Rolling        | Rolling with batch  |
| Rolling Update Batch Size   | N/A            | 50%            | 33%                 |
| Health Reporting             | Basic          | Enhanced       | Enhanced            |
| Root Volume Size            | 10 GB          | 20 GB          | 20 GB               |
| Root Volume Type            | gp3            | gp3            | gp3                 |

**IAM Roles**:
- Instance profile role: S3 read (for deployment artifacts),
  CloudWatch Logs write, Secrets Manager read (for DB
  credentials), SSM managed instance core (for Systems Manager
  access).
- Service role: `aws-elasticbeanstalk-service-role` (managed by
  Beanstalk).

**Environment Variables** (set via Beanstalk settings):
- `NODE_ENV`: `development` | `qa` | `production`
- `DB_HOST`: RDS endpoint (from Terraform output)
- `DB_PORT`: `5432`
- `DB_NAME`: `app`
- `DB_SECRET_ARN`: Secrets Manager ARN for DB credentials
- `LOG_LEVEL`: `debug` | `info` | `warn`

### Outbound Internet Access

Backend requires NAT Gateway for:
- Third-party API calls (per clarification Q1)
- npm package downloads during Beanstalk deployment
- AWS API calls to services outside VPC (Secrets Manager,
  CloudWatch, S3)

## 4. Frontend Architecture

### S3 Static Hosting

| Setting                      | Dev            | QA             | Prod           |
|------------------------------|----------------|----------------|----------------|
| Bucket Name Pattern          | `{project}-dev-frontend` | `{project}-qa-frontend` | `{project}-prod-frontend` |
| Versioning                   | Enabled        | Enabled        | Enabled        |
| Encryption                   | AES-256        | AES-256        | AES-256        |
| Block Public Access          | All blocked    | All blocked    | All blocked    |
| Lifecycle (noncurrent)       | Delete 30 days | Delete 30 days | Delete 30 days |

**Module**: `terraform-aws-modules/s3-bucket/aws` v5.10.0

### CloudFront Distribution

| Setting                      | Dev            | QA             | Prod           |
|------------------------------|----------------|----------------|----------------|
| Price Class                  | PriceClass_100 | PriceClass_100 | PriceClass_200 |
| Origin Access                | OAC            | OAC            | OAC            |
| Default TTL                  | 86400 (1d)     | 86400 (1d)     | 86400 (1d)     |
| Viewer Protocol Policy       | redirect-to-https | redirect-to-https | redirect-to-https |
| Custom Error Response (403)  | /index.html, 200 | /index.html, 200 | /index.html, 200 |
| Custom Error Response (404)  | /index.html, 200 | /index.html, 200 | /index.html, 200 |
| Logging                      | Disabled       | Enabled        | Enabled        |
| WAF                          | None           | None           | Optional       |

> Custom error responses return `/index.html` with 200 to
> support single-page application (SPA) client-side routing.

**Module**: `terraform-aws-modules/cloudfront/aws` v6.4.0

## 5. Database Architecture

### RDS PostgreSQL

| Setting                      | Dev            | QA             | Prod           |
|------------------------------|----------------|----------------|----------------|
| Engine                       | PostgreSQL 16.x | PostgreSQL 16.x | PostgreSQL 16.x |
| Instance Class               | db.t3.micro    | db.t3.small    | db.t3.medium   |
| Storage                      | 20 GB gp3      | 50 GB gp3      | 100 GB gp3     |
| Max Storage (autoscaling)    | 50 GB          | 100 GB         | 500 GB         |
| Multi-AZ                     | No             | No             | Yes            |
| Backup Retention             | 1 day          | 1 day          | 1 day          |
| Deletion Protection          | No             | No             | Yes            |
| Performance Insights         | Disabled       | Enabled (7d)   | Enabled (7d)   |
| Encryption                   | Yes (aws/rds)  | Yes (aws/rds)  | Yes (CMK)      |
| Storage Encrypted            | Yes            | Yes            | Yes            |
| Skip Final Snapshot          | Yes            | Yes            | No             |
| Log Exports                  | postgresql     | postgresql     | postgresql, upgrade |
| Parameter Group Family       | postgres16     | postgres16     | postgres16     |

**Module**: `terraform-aws-modules/rds/aws` v7.1.0

### Secrets Management

Database credentials are stored in AWS Secrets Manager:
- Secret name: `{project}/{env}/rds-credentials`
- Initial value: set via Terraform (random password generated)
- Rotation: None (manual in dev/qa), 90-day recommended in prod
- Accessed by: Beanstalk EC2 instances via IAM role
- KMS: Default (`aws/secretsmanager`) in dev/qa, CMK in prod

## 6. Monitoring & Observability Architecture

### CloudWatch Logs

| Log Source                    | Log Group Pattern                        | Retention |
|-------------------------------|------------------------------------------|-----------|
| Beanstalk (application)       | `/aws/elasticbeanstalk/{env}/app`        | 30 days   |
| Beanstalk (web server)        | `/aws/elasticbeanstalk/{env}/web`        | 30 days   |
| RDS PostgreSQL                | `/aws/rds/instance/{identifier}/postgresql` | 30 days |
| CloudFront (access logs)      | Via S3 → no CloudWatch (standard)        | 30 days (S3 lifecycle) |

### CloudWatch Alarms

| Alarm Name Pattern                 | Metric                           | Threshold     | Environment |
|------------------------------------|----------------------------------|---------------|-------------|
| `{env}-backend-cpu-high`           | Beanstalk CPUUtilization         | > 80% (5 min) | qa, prod    |
| `{env}-backend-unhealthy`          | Beanstalk EnvironmentHealth      | Degraded      | all         |
| `{env}-db-cpu-high`                | RDS CPUUtilization               | > 80% (5 min) | all         |
| `{env}-db-connections-high`        | RDS DatabaseConnections          | > 80% of max  | qa, prod    |
| `{env}-db-freeable-memory-low`     | RDS FreeableMemory               | < 256 MB      | all         |
| `{env}-db-free-storage-low`        | RDS FreeStorageSpace             | < 20%         | all         |
| `{env}-frontend-5xx-high`          | CloudFront 5xxErrorRate          | > 5% (5 min)  | qa, prod    |
| `{env}-frontend-4xx-high`          | CloudFront 4xxErrorRate          | > 25% (5 min) | prod        |

### CloudWatch Dashboard

One dashboard per environment containing:
- Backend: request count, latency (p50, p95, p99), error rate,
  instance count, CPU utilization
- Database: connections, CPU, freeable memory, read/write
  latency, queue depth
- Frontend: request count, cache hit rate, error rates

## 7. DNS & Certificate Architecture

### Route 53

| Record                        | Type   | Target                              |
|-------------------------------|--------|-------------------------------------|
| `{env}.{domain}`              | A      | CloudFront distribution (alias)     |
| `api.{env}.{domain}`          | CNAME  | Beanstalk environment CNAME         |
| `{domain}` (prod only)        | A      | CloudFront distribution (alias)     |
| `api.{domain}` (prod only)    | CNAME  | Beanstalk environment CNAME         |

### ACM Certificates

- Frontend: ACM certificate in `us-east-1` (CloudFront
  requirement) for `{env}.{domain}` and `*.{env}.{domain}`
- Backend: ACM certificate in deployment region for
  `api.{env}.{domain}`

> DNS and certificates are optional at initial deployment.
> Beanstalk provides a default CNAME and CloudFront provides
> a `*.cloudfront.net` domain. Custom domains can be added
> later.

## 8. State Management Architecture

### Terraform Backend

```
S3 Bucket: {project}-terraform-state
DynamoDB Table: {project}-terraform-locks

State Keys:
  common/terraform.tfstate
  dev/terraform.tfstate
  qa/terraform.tfstate
  prod/terraform.tfstate
```

- **S3 bucket**: Versioning enabled, AES-256 encryption, block
  all public access, lifecycle rule to delete noncurrent
  versions after 90 days.
- **DynamoDB table**: PAY_PER_REQUEST billing, partition key
  `LockID` (String). Provides state locking to prevent
  concurrent modifications.
- **Bootstrap**: Created by `iac/common/` root module before
  any environment is provisioned.

## 9. Project Structure

```
iac/
├── common/                      # Bootstrap: state backend
│   ├── main.tf                  # S3 bucket + DynamoDB table
│   ├── variables.tf
│   ├── outputs.tf
│   ├── providers.tf             # AWS provider, no backend (local state)
│   └── terraform.tfvars
│
├── modules/                     # Reusable modules
│   ├── networking/              # VPC, subnets, NAT, security groups
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── beanstalk/               # EB app + environment + IAM
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── database/                # RDS + Secrets Manager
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
│   │   ├── providers.tf         # AWS provider + S3 backend
│   │   ├── terraform.tfvars     # Dev-specific variable values
│   │   └── backend.tf           # S3 backend config
│   ├── qa/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   ├── providers.tf
│   │   ├── terraform.tfvars
│   │   └── backend.tf
│   └── prod/
│       ├── main.tf
│       │── variables.tf
│       ├── outputs.tf
│       ├── providers.tf
│       ├── terraform.tfvars
│       └── backend.tf
```

## 10. Environment Sizing Summary

| Resource            | Dev                  | QA                   | Prod                        |
|---------------------|----------------------|----------------------|-----------------------------|
| VPC                 | /16, 2 AZs          | /16, 2 AZs          | /16, 2 AZs                 |
| NAT Gateway         | 1                    | 1                    | 2                           |
| Beanstalk Type      | SingleInstance       | LoadBalanced         | LoadBalanced                |
| EC2 Instance        | t3.micro × 1        | t3.small × 1-2      | t3.medium × 2-10           |
| RDS Instance        | db.t3.micro          | db.t3.small          | db.t3.medium                |
| RDS Storage         | 20 GB gp3            | 50 GB gp3            | 100 GB gp3                 |
| RDS Multi-AZ        | No                   | No                   | Yes                         |
| CloudFront Class    | PriceClass_100       | PriceClass_100       | PriceClass_200              |
| Est. Monthly Cost   | ~$80-120             | ~$250-350            | ~$800-1,500                 |
