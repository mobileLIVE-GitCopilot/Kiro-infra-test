# -----------------------------------------------------------------------------
# Module: monitoring — Outputs
# -----------------------------------------------------------------------------

output "dashboard_arn" {
  description = "CloudWatch dashboard ARN"
  value       = aws_cloudwatch_dashboard.main.dashboard_arn
}

output "log_group_arns" {
  description = "List of all created log group ARNs"
  value = [
    aws_cloudwatch_log_group.beanstalk_app.arn,
    aws_cloudwatch_log_group.beanstalk_web.arn,
    aws_cloudwatch_log_group.rds_postgresql.arn,
  ]
}

output "alarm_arns" {
  description = "List of all created alarm ARNs"
  value = concat(
    [
      aws_cloudwatch_metric_alarm.backend_unhealthy.arn,
      aws_cloudwatch_metric_alarm.db_cpu_high.arn,
      aws_cloudwatch_metric_alarm.db_freeable_memory_low.arn,
      aws_cloudwatch_metric_alarm.db_free_storage_low.arn,
    ],
    var.enable_enhanced_alarms ? [
      aws_cloudwatch_metric_alarm.backend_cpu_high[0].arn,
      aws_cloudwatch_metric_alarm.db_connections_high[0].arn,
      aws_cloudwatch_metric_alarm.frontend_5xx_high[0].arn,
      aws_cloudwatch_metric_alarm.frontend_4xx_high[0].arn,
    ] : []
  )
}
