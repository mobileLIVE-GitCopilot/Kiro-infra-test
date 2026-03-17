# Three-Tier Application Infrastructure

Terraform IaC for a three-tier web application on AWS:
**Frontend** (S3 + CloudFront), **Backend** (Elastic Beanstalk Node.js),
**Database** (RDS PostgreSQL).

## Directory Structure

```
iac/
├── common/                      # Bootstrap: S3 state bucket + DynamoDB lock table
│   ├── providers.tf
│   ├── variables.tf
│   ├── main.tf
│   ├── outputs.tf
│   └── terraform.tfvars
├── modules/
│   ├── networking/              # VPC, subnets, NAT Gateway, security groups
│   ├── database/                # RDS PostgreSQL + Secrets Manager
│   ├── beanstalk/               # Elastic Beanstalk app + environment + IAM
│   ├── frontend/                # S3 bucket + CloudFront CDN (OAC)
│   └── monitoring/              # CloudWatch logs, alarms, dashboard
└── environments/
    ├── dev/                     # Development environment
    ├── qa/                      # QA / staging environment
    └── prod/                    # Production environment
```

## Prerequisites

- **Terraform** >= 1.5 (tested with 1.9.5)
- **AWS CLI** configured with valid credentials
- **AWS Provider** >= 6.28

## Module Descriptions

| Module       | Purpose                                              |
|--------------|------------------------------------------------------|
| `networking` | VPC with 3-tier subnets, NAT Gateway, security groups |
| `database`   | RDS PostgreSQL (gp3, encrypted), Secrets Manager      |
| `beanstalk`  | Elastic Beanstalk (Node.js 20, AL2023), IAM roles     |
| `frontend`   | S3 static site + CloudFront with OAC + SPA routing    |
| `monitoring` | CloudWatch log groups, metric alarms, dashboard       |

## Environment Configuration

| Setting              | Dev            | QA             | Prod                |
|----------------------|----------------|----------------|---------------------|
| VPC CIDR             | 10.0.0.0/16    | 10.1.0.0/16    | 10.2.0.0/16         |
| EB Type              | SingleInstance | LoadBalanced   | LoadBalanced        |
| Instance Type        | t3.micro       | t3.small       | t3.medium           |
| Min/Max Instances    | 1/1            | 1/2            | 2/10                |
| DB Instance          | db.t3.micro    | db.t3.small    | db.t3.medium        |
| Multi-AZ             | No             | No             | Yes                 |
| NAT Gateways         | 1 (shared)     | 1 (shared)     | 2 (one per AZ)      |
| CloudFront Price     | PriceClass_100 | PriceClass_100 | PriceClass_200      |
| Enhanced Alarms      | No             | Yes            | Yes                 |

## Provisioning Order

```bash
# 1. Bootstrap state backend (one-time)
cd iac/common
terraform init
terraform apply -var-file=terraform.tfvars

# 2. Deploy dev environment
cd ../environments/dev
terraform init
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars

# 3. Deploy QA environment
cd ../qa
terraform init
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars

# 4. Deploy production environment
cd ../prod
terraform init
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
```

## Teardown Order (reverse)

```bash
# Destroy in reverse order
cd iac/environments/prod && terraform destroy -var-file=terraform.tfvars
cd ../qa && terraform destroy -var-file=terraform.tfvars
cd ../dev && terraform destroy -var-file=terraform.tfvars
cd ../../common && terraform destroy -var-file=terraform.tfvars
```

## Key Design Decisions

- **OAC over OAI**: CloudFront uses Origin Access Control (recommended over legacy OAI)
- **Secrets Manager**: DB credentials stored in Secrets Manager, not environment variables
- **Single NAT Gateway**: Dev/QA use single NAT for cost savings; prod uses one per AZ
- **Modular**: All resources in reusable modules; environments only set variable values
- **Community Modules**: Uses terraform-aws-modules for VPC, RDS, S3, and CloudFront
