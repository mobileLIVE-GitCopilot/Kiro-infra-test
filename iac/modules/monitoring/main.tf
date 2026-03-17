# -----------------------------------------------------------------------------
# Module: monitoring — Main
# Purpose: CloudWatch log groups, metric alarms, and dashboard
# -----------------------------------------------------------------------------

locals {
  name_prefix   = "${var.project_name}-${var.environment}"
  sns_topic_arn = var.alarm_sns_topic_arn != null ? var.alarm_sns_topic_arn : aws_sns_topic.alarms[0].arn
}

# ---------------------------------------------------------------------------
# SNS Topic (conditional — created only if not provided externally)
# ---------------------------------------------------------------------------
resource "aws_sns_topic" "alarms" {
  count = var.alarm_sns_topic_arn == null ? 1 : 0

  name = "${local.name_prefix}-alarms"

  tags = merge(var.tags, {
    Module = "monitoring"
  })
}

# ---------------------------------------------------------------------------
# CloudWatch Log Groups
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "beanstalk_app" {
  name              = "/aws/elasticbeanstalk/${var.beanstalk_environment_name}/app"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Module = "monitoring"
    Tier   = "backend"
  })
}

resource "aws_cloudwatch_log_group" "beanstalk_web" {
  name              = "/aws/elasticbeanstalk/${var.beanstalk_environment_name}/web"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Module = "monitoring"
    Tier   = "backend"
  })
}

resource "aws_cloudwatch_log_group" "rds_postgresql" {
  name              = "/aws/rds/instance/${var.db_instance_id}/postgresql"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Module = "monitoring"
    Tier   = "data"
  })
}

# ---------------------------------------------------------------------------
# Base Alarms (all environments)
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "backend_unhealthy" {
  alarm_name          = "${var.environment}-backend-unhealthy"
  alarm_description   = "Beanstalk environment health is Degraded"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "EnvironmentHealth"
  namespace           = "AWS/ElasticBeanstalk"
  statistic           = "Maximum"
  period              = 300
  threshold           = 20 # Degraded = 20

  dimensions = {
    EnvironmentName = var.beanstalk_environment_name
  }

  alarm_actions = [local.sns_topic_arn]
  ok_actions    = [local.sns_topic_arn]

  tags = merge(var.tags, {
    Module = "monitoring"
  })
}

resource "aws_cloudwatch_metric_alarm" "db_cpu_high" {
  alarm_name          = "${var.environment}-db-cpu-high"
  alarm_description   = "RDS CPU utilization > 80%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  statistic           = "Average"
  period              = 300
  threshold           = 80

  dimensions = {
    DBInstanceIdentifier = var.db_instance_id
  }

  alarm_actions = [local.sns_topic_arn]
  ok_actions    = [local.sns_topic_arn]

  tags = merge(var.tags, {
    Module = "monitoring"
  })
}

resource "aws_cloudwatch_metric_alarm" "db_freeable_memory_low" {
  alarm_name          = "${var.environment}-db-freeable-memory-low"
  alarm_description   = "RDS freeable memory < 256 MB"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "FreeableMemory"
  namespace           = "AWS/RDS"
  statistic           = "Average"
  period              = 300
  threshold           = 268435456 # 256 MB in bytes

  dimensions = {
    DBInstanceIdentifier = var.db_instance_id
  }

  alarm_actions = [local.sns_topic_arn]
  ok_actions    = [local.sns_topic_arn]

  tags = merge(var.tags, {
    Module = "monitoring"
  })
}

resource "aws_cloudwatch_metric_alarm" "db_free_storage_low" {
  alarm_name          = "${var.environment}-db-free-storage-low"
  alarm_description   = "RDS free storage space < 20%"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  statistic           = "Average"
  period              = 300
  threshold           = 4294967296 # ~4 GB (20% of 20 GB default; environments should override)

  dimensions = {
    DBInstanceIdentifier = var.db_instance_id
  }

  alarm_actions = [local.sns_topic_arn]
  ok_actions    = [local.sns_topic_arn]

  tags = merge(var.tags, {
    Module = "monitoring"
  })
}

# ---------------------------------------------------------------------------
# Enhanced Alarms (qa/prod only — conditional)
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "backend_cpu_high" {
  count = var.enable_enhanced_alarms ? 1 : 0

  alarm_name          = "${var.environment}-backend-cpu-high"
  alarm_description   = "Beanstalk CPU utilization > 80%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  statistic           = "Average"
  period              = 300
  threshold           = 80

  dimensions = {
    AutoScalingGroupName = var.autoscaling_group_name
  }

  alarm_actions = [local.sns_topic_arn]
  ok_actions    = [local.sns_topic_arn]

  tags = merge(var.tags, {
    Module = "monitoring"
  })
}

resource "aws_cloudwatch_metric_alarm" "db_connections_high" {
  count = var.enable_enhanced_alarms ? 1 : 0

  alarm_name          = "${var.environment}-db-connections-high"
  alarm_description   = "RDS database connections > 80% of max"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  statistic           = "Average"
  period              = 300
  threshold           = 80 # Approximate 80% of max for db.t3.micro (~97 max)

  dimensions = {
    DBInstanceIdentifier = var.db_instance_id
  }

  alarm_actions = [local.sns_topic_arn]
  ok_actions    = [local.sns_topic_arn]

  tags = merge(var.tags, {
    Module = "monitoring"
  })
}

resource "aws_cloudwatch_metric_alarm" "frontend_5xx_high" {
  count = var.enable_enhanced_alarms ? 1 : 0

  alarm_name          = "${var.environment}-frontend-5xx-high"
  alarm_description   = "CloudFront 5xx error rate > 5%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "5xxErrorRate"
  namespace           = "AWS/CloudFront"
  statistic           = "Average"
  period              = 300
  threshold           = 5

  dimensions = {
    DistributionId = var.cloudfront_distribution_id
    Region         = "Global"
  }

  alarm_actions = [local.sns_topic_arn]
  ok_actions    = [local.sns_topic_arn]

  tags = merge(var.tags, {
    Module = "monitoring"
  })
}

resource "aws_cloudwatch_metric_alarm" "frontend_4xx_high" {
  count = var.enable_enhanced_alarms ? 1 : 0

  alarm_name          = "${var.environment}-frontend-4xx-high"
  alarm_description   = "CloudFront 4xx error rate > 25%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "4xxErrorRate"
  namespace           = "AWS/CloudFront"
  statistic           = "Average"
  period              = 300
  threshold           = 25

  dimensions = {
    DistributionId = var.cloudfront_distribution_id
    Region         = "Global"
  }

  alarm_actions = [local.sns_topic_arn]
  ok_actions    = [local.sns_topic_arn]

  tags = merge(var.tags, {
    Module = "monitoring"
  })
}

# ---------------------------------------------------------------------------
# CloudWatch Dashboard
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${local.name_prefix}-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      # --- Backend Tier ---
      {
        type   = "text"
        x      = 0
        y      = 0
        width  = 24
        height = 1
        properties = {
          markdown = "# Backend Tier — ${var.beanstalk_environment_name}"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 1
        width  = 8
        height = 6
        properties = {
          metrics = [
            ["AWS/EC2", "CPUUtilization", "AutoScalingGroupName", var.autoscaling_group_name, { stat = "Average" }]
          ]
          period = 300
          title  = "Backend CPU Utilization"
          region = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 8
        y      = 1
        width  = 8
        height = 6
        properties = {
          metrics = [
            ["AWS/ElasticBeanstalk", "ApplicationRequestsTotal", "EnvironmentName", var.beanstalk_environment_name, { stat = "Sum" }]
          ]
          period = 300
          title  = "Backend Request Count"
          region = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 16
        y      = 1
        width  = 8
        height = 6
        properties = {
          metrics = [
            ["AWS/ElasticBeanstalk", "ApplicationLatencyP50", "EnvironmentName", var.beanstalk_environment_name, { stat = "Average", label = "p50" }],
            ["AWS/ElasticBeanstalk", "ApplicationLatencyP95", "EnvironmentName", var.beanstalk_environment_name, { stat = "Average", label = "p95" }],
            ["AWS/ElasticBeanstalk", "ApplicationLatencyP99", "EnvironmentName", var.beanstalk_environment_name, { stat = "Average", label = "p99" }]
          ]
          period = 300
          title  = "Backend Latency (p50/p95/p99)"
          region = "us-east-1"
        }
      },
      # --- Database Tier ---
      {
        type   = "text"
        x      = 0
        y      = 7
        width  = 24
        height = 1
        properties = {
          markdown = "# Database Tier — ${var.db_instance_id}"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 8
        width  = 6
        height = 6
        properties = {
          metrics = [
            ["AWS/RDS", "CPUUtilization", "DBInstanceIdentifier", var.db_instance_id, { stat = "Average" }]
          ]
          period = 300
          title  = "DB CPU Utilization"
          region = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 6
        y      = 8
        width  = 6
        height = 6
        properties = {
          metrics = [
            ["AWS/RDS", "DatabaseConnections", "DBInstanceIdentifier", var.db_instance_id, { stat = "Average" }]
          ]
          period = 300
          title  = "DB Connections"
          region = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 8
        width  = 6
        height = 6
        properties = {
          metrics = [
            ["AWS/RDS", "FreeableMemory", "DBInstanceIdentifier", var.db_instance_id, { stat = "Average" }]
          ]
          period = 300
          title  = "DB Freeable Memory"
          region = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 18
        y      = 8
        width  = 6
        height = 6
        properties = {
          metrics = [
            ["AWS/RDS", "ReadLatency", "DBInstanceIdentifier", var.db_instance_id, { stat = "Average", label = "Read" }],
            ["AWS/RDS", "WriteLatency", "DBInstanceIdentifier", var.db_instance_id, { stat = "Average", label = "Write" }]
          ]
          period = 300
          title  = "DB Read/Write Latency"
          region = "us-east-1"
        }
      },
      # --- Frontend Tier ---
      {
        type   = "text"
        x      = 0
        y      = 14
        width  = 24
        height = 1
        properties = {
          markdown = "# Frontend Tier — ${var.cloudfront_distribution_id}"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 15
        width  = 8
        height = 6
        properties = {
          metrics = [
            ["AWS/CloudFront", "Requests", "DistributionId", var.cloudfront_distribution_id, "Region", "Global", { stat = "Sum" }]
          ]
          period = 300
          title  = "Frontend Request Count"
          region = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 8
        y      = 15
        width  = 8
        height = 6
        properties = {
          metrics = [
            ["AWS/CloudFront", "CacheHitRate", "DistributionId", var.cloudfront_distribution_id, "Region", "Global", { stat = "Average" }]
          ]
          period = 300
          title  = "Frontend Cache Hit Rate"
          region = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 16
        y      = 15
        width  = 8
        height = 6
        properties = {
          metrics = [
            ["AWS/CloudFront", "5xxErrorRate", "DistributionId", var.cloudfront_distribution_id, "Region", "Global", { stat = "Average", label = "5xx" }],
            ["AWS/CloudFront", "4xxErrorRate", "DistributionId", var.cloudfront_distribution_id, "Region", "Global", { stat = "Average", label = "4xx" }]
          ]
          period = 300
          title  = "Frontend Error Rates"
          region = "us-east-1"
        }
      }
    ]
  })
}
