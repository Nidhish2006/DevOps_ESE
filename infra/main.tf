provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]
  default_tags {
    tags = local.tags
  }
}
locals {
  name = "campusstack-${var.environment}"
  tags = {
    Project     = "CampusStack"
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "Terraform"
  }
}
data "aws_caller_identity" "operator" {
  lifecycle {
    postcondition {
      condition     = can(regex("^arn:[^:]+:sts::[0-9]{12}:assumed-role/", self.arn))
      error_message = "Authenticate with an assumed IAM role before running workload Terraform."
    }
  }
}
data "aws_availability_zones" "available" {
  state = "available"
  filter {
    name   = "zone-type"
    values = ["availability-zone"]
  }
}
module "network" {
  source   = "./modules/network"
  name     = local.name
  vpc_cidr = var.vpc_cidr
  zones    = slice(sort(data.aws_availability_zones.available.names), 0, 2)
}
module "database" {
  source            = "./modules/database"
  name              = local.name
  subnet_ids        = module.network.database_subnets
  security_group_id = aws_security_group.tier["db"].id
}
module "compute" {
  source              = "./modules/compute"
  name                = local.name
  environment         = var.environment
  tags                = local.tags
  vpc_id              = module.network.vpc_id
  public_subnets      = module.network.public_subnets
  app_subnets         = module.network.app_subnets
  alb_group           = aws_security_group.tier["alb"].id
  app_group           = aws_security_group.tier["app"].id
  db_host             = module.database.host
  db_secret           = module.database.secret_arn
  certificate_arn     = var.certificate_arn
  infrastructure_demo = var.infrastructure_demo
  rehearsal_website   = var.rehearsal_website
  artifact_bucket     = var.artifact_bucket
  release_sha         = var.release_sha
  region              = var.region
  log_group_name      = aws_cloudwatch_log_group.app.name
  log_group_arn       = aws_cloudwatch_log_group.app.arn
  depends_on          = [aws_vpc_security_group_egress_rule.app_https, aws_vpc_security_group_ingress_rule.app, aws_vpc_security_group_ingress_rule.db]
}
