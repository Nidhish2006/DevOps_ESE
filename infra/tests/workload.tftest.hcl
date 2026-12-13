mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { arn = "arn:aws:sts::123456789012:assumed-role/ExamRole/test" }
  }
  mock_data "aws_availability_zones" {
    defaults = { names = ["ap-south-1a", "ap-south-1b"] }
  }
}
variables {
  account_id      = "123456789012"
  examiner_cidr   = "192.0.2.10/32"
  certificate_arn = "arn:aws:acm:ap-south-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"
  artifact_bucket = "campusstack-synthetic-test"
  release_sha     = "0000000000000000000000000000000000000000"
}
run "matching_environment" {
  command = plan
  assert {
    condition     = length(module.network.public_subnets) == 2 && length(module.network.app_subnets) == 2 && length(module.network.database_subnets) == 2
    error_message = "Each tier must span two subnets."
  }
}
run "reject_unknown_environment" {
  command = plan
  variables {
    environment = "invalid"
  }
  expect_failures = [var.environment]
}

run "reject_iam_user" {
  command = plan
  override_data {
    target = data.aws_caller_identity.operator
    values = { arn = "arn:aws:iam::123456789012:user/synthetic-test" }
  }
  expect_failures = [data.aws_caller_identity.operator]
}

run "infrastructure_demo_has_private_ingress_without_app_inputs" {
  command = plan
  variables {
    infrastructure_demo = true
    examiner_cidr       = null
    certificate_arn     = null
    artifact_bucket     = null
    release_sha         = null
  }
  assert {
    condition     = aws_vpc_security_group_ingress_rule.alb.cidr_ipv4 == var.vpc_cidr && aws_vpc_security_group_ingress_rule.alb.from_port == 80
    error_message = "Demo ingress must accept HTTP only from the VPC."
  }
  assert {
    condition     = !aws_cloudwatch_metric_alarm.targets.actions_enabled
    error_message = "An intentionally empty fleet must not send a no-healthy-target alarm."
  }
}
