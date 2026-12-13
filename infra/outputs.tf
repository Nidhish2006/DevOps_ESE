output "alb_dns_name" {
  value = module.compute.alb_dns_name
}
output "autoscaling_group_name" {
  value = module.compute.asg_name
}
output "target_group_arn" {
  value = module.compute.target_group_arn
}
