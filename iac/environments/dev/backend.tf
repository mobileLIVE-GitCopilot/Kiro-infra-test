# -----------------------------------------------------------------------------
# Environment: dev — S3 Backend Configuration
# -----------------------------------------------------------------------------

terraform {
  backend "local" {
    path = "terraform.tfstate"
   # bucket         = "threetier-terraform-state"
   # key            = "dev/terraform.tfstate"
   # region         = "us-east-1"
   # dynamodb_table = "threetier-terraform-locks"
   # encrypt        = true
  }
}
