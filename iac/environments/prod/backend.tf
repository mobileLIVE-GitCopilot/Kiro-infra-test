# -----------------------------------------------------------------------------
# Environment: prod — S3 Backend Configuration
# -----------------------------------------------------------------------------

terraform {
  backend "s3" {
    bucket         = "threetier-terraform-state"
    key            = "prod/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "threetier-terraform-locks"
    encrypt        = true
  }
}
