# Quickstart: Three-Tier Application Infrastructure

**Branch**: `001-three-tier-app`
**Date**: 2026-02-20

---

## Prerequisites

1. **Terraform** >= 1.12 installed ([install guide](https://developer.hashicorp.com/terraform/install))
2. **AWS CLI** v2 installed and configured ([install guide](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html))
3. **AWS credentials** configured with sufficient permissions:
   - IAM, VPC, EC2, RDS, S3, CloudFront, Elastic Beanstalk,
     CloudWatch, Secrets Manager, DynamoDB, Route 53, ACM
4. **tflint** installed (optional, recommended) ([install guide](https://github.com/terraform-linters/tflint))
5. **Checkov** installed (optional, recommended) ([install guide](https://www.checkov.io/2.Basics/Installing%20Checkov.html))

## Provisioning Order

Infrastructure must be provisioned in this order due to
state backend dependencies:

```
1. common/     → Creates S3 bucket + DynamoDB for state backend
2. dev/        → First environment (validate patterns)
3. qa/         → Second environment
4. prod/       → Production (last, after validation in lower envs)
```

## Step 1: Bootstrap State Backend

```bash
cd iac/common
terraform init
terraform validate
terraform plan
terraform apply
```

This creates:
- S3 bucket for Terraform state storage
- DynamoDB table for state locking

> **Note**: The common directory uses local state. Do NOT
> migrate it to remote state — it creates a chicken-and-egg
> problem.

## Step 2: Provision Dev Environment

```bash
cd iac/environments/dev
terraform init
terraform validate
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
```

### Verify deployment:

```bash
# Get outputs
terraform output

# Test backend endpoint
curl $(terraform output -raw beanstalk_endpoint_url)

# Verify CloudFront distribution
curl -I $(terraform output -raw cloudfront_domain_name)
```

## Step 3: Provision QA Environment

```bash
cd iac/environments/qa
terraform init
terraform validate
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
```

## Step 4: Provision Prod Environment

```bash
cd iac/environments/prod
terraform init
terraform validate
terraform plan -var-file=terraform.tfvars

# Review plan carefully before applying to production
terraform apply -var-file=terraform.tfvars
```

## Validation Commands

Run these after each environment to verify:

```bash
# Syntax and configuration validity
terraform validate

# Format check (fix with terraform fmt)
terraform fmt -check -recursive

# Lint (if tflint installed)
tflint --init
tflint

# Security scan (if checkov installed)
checkov -d . --framework terraform
```

## Teardown Order

Destroy environments in reverse order:

```bash
# 1. Production (requires deletion protection removal first)
cd iac/environments/prod
# Temporarily disable deletion protection on RDS if enabled
terraform apply -var-file=terraform.tfvars -var="deletion_protection=false"
terraform destroy -var-file=terraform.tfvars

# 2. QA
cd iac/environments/qa
terraform destroy -var-file=terraform.tfvars

# 3. Dev
cd iac/environments/dev
terraform destroy -var-file=terraform.tfvars

# 4. Common (state backend — LAST)
cd iac/common
terraform destroy
```

> **Warning**: Destroying the common infrastructure deletes
> the state backend. Ensure all environment states are
> destroyed first. Consider keeping the state bucket even
> after teardown for audit purposes.

## Deploying Application Code

### Backend (Beanstalk)

After infrastructure is provisioned, deploy application code
using the AWS CLI or Beanstalk CLI:

```bash
# Package and deploy using EB CLI
cd your-nodejs-app/
eb init --region <region>
eb deploy <environment-name>

# Or using AWS CLI
aws elasticbeanstalk create-application-version \
  --application-name <app-name> \
  --version-label v1 \
  --source-bundle S3Bucket=<deploy-bucket>,S3Key=app.zip

aws elasticbeanstalk update-environment \
  --environment-name <env-name> \
  --version-label v1
```

### Frontend (S3 + CloudFront)

```bash
# Build static assets
cd your-frontend-app/
npm run build

# Upload to S3
aws s3 sync dist/ s3://<frontend-bucket-name>/ --delete

# Invalidate CloudFront cache
aws cloudfront create-invalidation \
  --distribution-id <distribution-id> \
  --paths "/*"
```

## Environment Variables Reference

| Variable            | Dev Value       | QA Value        | Prod Value       |
|---------------------|-----------------|-----------------|------------------|
| `project_name`      | `threetier`     | `threetier`     | `threetier`      |
| `environment`       | `dev`           | `qa`            | `prod`           |
| `aws_region`        | `us-east-1`     | `us-east-1`     | `us-east-1`      |
| `vpc_cidr`          | `10.0.0.0/16`  | `10.1.0.0/16`  | `10.2.0.0/16`   |
| `instance_type`     | `t3.micro`      | `t3.small`      | `t3.medium`      |
| `db_instance_class` | `db.t3.micro`   | `db.t3.small`   | `db.t3.medium`   |
| `min_instances`     | `1`             | `1`             | `2`              |
| `max_instances`     | `1`             | `2`             | `10`             |
| `multi_az`          | `false`         | `false`         | `true`           |

## Cost Estimates

| Environment | Monthly Estimate | Primary Drivers                        |
|-------------|-----------------|----------------------------------------|
| Dev         | ~$80-120        | NAT Gateway, t3.micro EC2, db.t3.micro |
| QA          | ~$250-350       | NAT Gateway, t3.small EC2, db.t3.small |
| Prod        | ~$800-1,500     | 2× NAT, t3.medium × 2-10, Multi-AZ RDS |
| **Total**   | **~$1,130-1,970** | All three environments combined      |
