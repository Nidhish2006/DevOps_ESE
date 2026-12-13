variable "alert_email" {
  description = "Optional SNS recipient. Confirm the subscription from the email after provisioning."
  type        = string
  default     = null
}

variable "dashboard_health_title" {
  description = "Label for the dashboard's healthy-targets widget. Changing it updates only the dashboard."
  type        = string
  default     = "Healthy targets"
}

resource "aws_cloudwatch_log_group" "app" {
  name              = "/campusstack/${var.environment}/app"
  retention_in_days = 7
}
resource "aws_sns_topic" "alarms" {
  name = "${local.name}-alarms"
}
resource "aws_sns_topic_subscription" "email" {
  count     = var.alert_email == null ? 0 : 1
  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
locals {
  alb_dimensions    = { LoadBalancer = module.compute.alb_arn_suffix }
  target_dimensions = merge(local.alb_dimensions, { TargetGroup = module.compute.target_group_suffix })
}
resource "aws_cloudwatch_metric_alarm" "targets" {
  alarm_name          = "${local.name}-no-healthy-targets"
  alarm_description   = "The ALB reports no healthy application targets."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HealthyHostCount"
  dimensions          = local.target_dimensions
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 1
  comparison_operator = "LessThanThreshold"
  treat_missing_data  = "breaching"
  actions_enabled     = !var.infrastructure_demo || var.rehearsal_website
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
}
resource "aws_cloudwatch_metric_alarm" "errors" {
  alarm_name          = "${local.name}-http-5xx"
  alarm_description   = "The application returned at least five HTTP 5xx responses in one minute."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  dimensions          = local.alb_dimensions
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 5
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarms.arn]
}
resource "aws_cloudwatch_dashboard" "app" {
  dashboard_name = local.name
  dashboard_body = jsonencode({
    widgets = [
      { type = "metric", x = 0, y = 0, width = 8, height = 6, properties = {
        title   = var.dashboard_health_title, region = var.region, period = 60, stat = "Maximum",
        metrics = [["AWS/ApplicationELB", "HealthyHostCount", "LoadBalancer", module.compute.alb_arn_suffix, "TargetGroup", module.compute.target_group_suffix]]
      } },
      { type = "metric", x = 8, y = 0, width = 8, height = 6, properties = {
        title   = "Application 5xx", region = var.region, period = 60, stat = "Sum",
        metrics = [["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count", "LoadBalancer", module.compute.alb_arn_suffix]]
      } },
      { type = "metric", x = 16, y = 0, width = 8, height = 6, properties = {
        title   = "Target latency", region = var.region, period = 60, stat = "p95",
        metrics = [["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", module.compute.alb_arn_suffix]]
      } }
    ]
  })
}
output "alarm_topic_arn" {
  value = aws_sns_topic.alarms.arn
}
output "release_sha" {
  value = var.release_sha
}
output "launch_template_version" {
  value = module.compute.launch_template_version
}
