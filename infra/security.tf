resource "aws_security_group" "tier" {
  for_each    = toset(["alb", "app", "db"])
  name        = "${local.name}-${each.key}"
  description = "CampusStack ${each.key} tier"
  vpc_id      = module.network.vpc_id
}
resource "aws_vpc_security_group_ingress_rule" "alb" {
  security_group_id            = aws_security_group.tier["alb"].id
  ip_protocol                  = "tcp"
  from_port                    = var.infrastructure_demo ? 80 : 443
  to_port                      = var.infrastructure_demo ? 80 : 443
  cidr_ipv4                    = var.rehearsal_website ? null : (var.infrastructure_demo ? var.vpc_cidr : var.examiner_cidr)
  referenced_security_group_id = var.rehearsal_website ? aws_security_group.tier["app"].id : null
}

resource "aws_vpc_security_group_egress_rule" "rehearsal_tunnel" {
  count                        = var.rehearsal_website ? 1 : 0
  security_group_id            = aws_security_group.tier["app"].id
  referenced_security_group_id = aws_security_group.tier["alb"].id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  description                  = "Allow the app instance to relay the Session Manager tunnel to the internal ALB."
}
resource "aws_vpc_security_group_egress_rule" "alb" {
  security_group_id            = aws_security_group.tier["alb"].id
  ip_protocol                  = "tcp"
  from_port                    = 8443
  to_port                      = 8443
  referenced_security_group_id = aws_security_group.tier["app"].id
}
resource "aws_vpc_security_group_ingress_rule" "app" {
  security_group_id            = aws_security_group.tier["app"].id
  ip_protocol                  = "tcp"
  from_port                    = 8443
  to_port                      = 8443
  referenced_security_group_id = aws_security_group.tier["alb"].id
}
resource "aws_vpc_security_group_egress_rule" "app_https" {
  security_group_id = aws_security_group.tier["app"].id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}
resource "aws_vpc_security_group_egress_rule" "app_mysql" {
  security_group_id            = aws_security_group.tier["app"].id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
  referenced_security_group_id = aws_security_group.tier["db"].id
}
resource "aws_vpc_security_group_ingress_rule" "db" {
  security_group_id            = aws_security_group.tier["db"].id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
  referenced_security_group_id = aws_security_group.tier["app"].id
}
