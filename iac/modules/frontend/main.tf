# -----------------------------------------------------------------------------
# Module: frontend — Main
# Purpose: S3 static hosting + CloudFront CDN with OAC
# -----------------------------------------------------------------------------

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  bucket_name = "${var.project_name}-${var.environment}-frontend"
}

# ---------------------------------------------------------------------------
# S3 Bucket for static frontend assets
# ---------------------------------------------------------------------------
module "frontend_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "5.10.0"

  bucket = local.bucket_name

  # Versioning
  versioning = {
    enabled = true
  }

  # Encryption
  server_side_encryption_configuration = {
    rule = {
      apply_server_side_encryption_by_default = {
        sse_algorithm = "AES256"
      }
      bucket_key_enabled = true
    }
  }

  # Block all public access
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  # Deny insecure transport
  attach_deny_insecure_transport_policy = true

  # Lifecycle — delete noncurrent versions after 30 days
  lifecycle_rule = [
    {
      id      = "cleanup-noncurrent"
      enabled = true

      noncurrent_version_expiration = {
        days = 30
      }
    }
  ]

  tags = merge(var.tags, {
    Module = "frontend"
    Tier   = "frontend"
  })
}

# ---------------------------------------------------------------------------
# CloudFront Origin Access Control
# ---------------------------------------------------------------------------
resource "aws_cloudfront_origin_access_control" "frontend" {
  name                              = "${local.name_prefix}-oac"
  description                       = "OAC for ${local.name_prefix} frontend S3 bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# ---------------------------------------------------------------------------
# CloudFront Distribution
# ---------------------------------------------------------------------------
module "cloudfront" {
  source  = "terraform-aws-modules/cloudfront/aws"
  version = "6.4.0"

  comment             = "${local.name_prefix} frontend distribution"
  enabled             = true
  is_ipv6_enabled     = true
  price_class         = var.price_class
  default_root_object = var.default_root_object
  wait_for_deployment = false

  # Aliases and certificate (optional)
  aliases = var.custom_domain != null ? [var.custom_domain] : []

  viewer_certificate = var.custom_domain != null ? {
    acm_certificate_arn      = var.acm_certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
    } : {
    cloudfront_default_certificate = true
  }

  # S3 Origin with OAC
  origin = {
    s3_frontend = {
      domain_name              = module.frontend_bucket.s3_bucket_bucket_regional_domain_name
      origin_access_control_id = aws_cloudfront_origin_access_control.frontend.id
    }
  }

  default_cache_behavior = {
    target_origin_id       = "s3_frontend"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    cache_policy_id          = "658327ea-f89d-4fab-a63d-7e88639e58f6" # CachingOptimized
    origin_request_policy_id = "88a5eaf4-2fd4-4709-b370-b4c650ea3fcf" # CORS-S3Origin
  }

  # SPA routing — return index.html for 403/404 errors
  custom_error_response = [
    {
      error_code            = 403
      response_code         = 200
      response_page_path    = "/index.html"
      error_caching_min_ttl = 10
    },
    {
      error_code            = 404
      response_code         = 200
      response_page_path    = "/index.html"
      error_caching_min_ttl = 10
    }
  ]

  tags = merge(var.tags, {
    Module = "frontend"
    Tier   = "frontend"
  })
}

# ---------------------------------------------------------------------------
# S3 Bucket Policy — grant CloudFront OAC read access
# ---------------------------------------------------------------------------
data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "cloudfront_oac" {
  statement {
    sid    = "AllowCloudFrontOAC"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    actions   = ["s3:GetObject"]
    resources = ["${module.frontend_bucket.s3_bucket_arn}/*"]

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [module.cloudfront.cloudfront_distribution_arn]
    }
  }
}

resource "aws_s3_bucket_policy" "frontend" {
  bucket = module.frontend_bucket.s3_bucket_id
  policy = data.aws_iam_policy_document.cloudfront_oac.json
}
