output "alb_dns_name" {
  value = aws_lb.app.dns_name
}
output "asg_name" {
  value = aws_autoscaling_group.app.name
}
output "target_group_arn" {
  value = aws_lb_target_group.app.arn
}
output "alb_arn_suffix" {
  value = aws_lb.app.arn_suffix
}
output "target_group_suffix" {
  value = aws_lb_target_group.app.arn_suffix
}
output "launch_template_version" {
  value = aws_launch_template.app.latest_version
}
