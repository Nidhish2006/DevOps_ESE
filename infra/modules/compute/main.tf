data "aws_partition" "current" {}
locals {
  run_application = !var.infrastructure_demo || var.rehearsal_website
}
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}
resource "aws_iam_role" "instance" {
  name = "${var.name}-instance"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Action = "sts:AssumeRole", Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" } }]
  })
}
resource "aws_iam_role_policy" "runtime" {
  role = aws_iam_role.instance.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat([
      { Effect = "Allow", Action = "secretsmanager:GetSecretValue", Resource = var.db_secret },
      { Effect = "Allow", Action = ["logs:CreateLogStream", "logs:PutLogEvents"], Resource = "${var.log_group_arn}:log-stream:*" },
      { Effect = "Allow", Action = "logs:DescribeLogStreams", Resource = var.log_group_arn }
      ], !local.run_application ? [] : [
      { Effect = "Allow", Action = "s3:GetObject", Resource = "arn:${data.aws_partition.current.partition}:s3:::${var.artifact_bucket}/releases/*/app.tar.gz" }
    ])
  })
}
resource "aws_iam_role_policy_attachment" "rehearsal_session_manager" {
  count      = var.rehearsal_website ? 1 : 0
  role       = aws_iam_role.instance.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}
resource "aws_iam_instance_profile" "app" {
  name = var.name
  role = aws_iam_role.instance.name
}
resource "aws_lb" "app" {
  name                       = var.name
  internal                   = var.infrastructure_demo
  load_balancer_type         = "application"
  security_groups            = [var.alb_group]
  subnets                    = var.infrastructure_demo ? var.app_subnets : var.public_subnets
  drop_invalid_header_fields = true
  preserve_host_header       = var.rehearsal_website
}
resource "aws_lb_target_group" "app" {
  name     = var.name
  port     = 8443
  protocol = "HTTPS"
  vpc_id   = var.vpc_id
  health_check {
    protocol = "HTTPS"
    path     = "/health"
    matcher  = "200"
  }
}
resource "aws_lb_listener" "app" {
  load_balancer_arn = aws_lb.app.arn
  port              = var.infrastructure_demo ? 80 : 443
  protocol          = var.infrastructure_demo ? "HTTP" : "HTTPS"
  certificate_arn   = var.infrastructure_demo ? null : var.certificate_arn
  ssl_policy        = var.infrastructure_demo ? null : "ELBSecurityPolicy-TLS13-1-2-2021-06"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

moved {
  from = aws_lb_listener.https
  to   = aws_lb_listener.app
}
resource "aws_launch_template" "app" {
  name_prefix            = "${var.name}-"
  image_id               = nonsensitive(data.aws_ssm_parameter.al2023.value)
  instance_type          = "t3.micro"
  vpc_security_group_ids = [var.app_group]
  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }
  metadata_options {
    http_tokens   = "required"
    http_endpoint = "enabled"
  }
  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_type           = "gp3"
      volume_size           = 8
      encrypted             = true
      delete_on_termination = true
    }
  }
  tag_specifications {
    resource_type = "volume"
    tags          = var.tags
  }
  user_data = !local.run_application ? null : base64encode(templatefile("${path.module}/startup.sh.tftpl", {
    config = base64encode(jsonencode({
      environment     = var.environment
      version         = var.release_sha
      region          = var.region
      db_host         = var.db_host
      db_port         = 3306
      db_name         = "campusstack"
      db_secret_arn   = var.db_secret
      trust_alb_proto = var.rehearsal_website
    }))
    release_uri            = base64encode("s3://${var.artifact_bucket}/releases/${var.release_sha}/app.tar.gz")
    region                 = base64encode(var.region)
    enable_session_manager = var.rehearsal_website
    agent_config = base64encode(jsonencode({
      logs = { logs_collected = { files = { collect_list = [{
        file_path       = "/var/log/campusstack.log"
        log_group_name  = var.log_group_name
        log_stream_name = "{instance_id}"
      }] } } }
    }))
  }))
}
resource "aws_autoscaling_group" "app" {
  name                      = var.name
  min_size                  = local.run_application ? 1 : 0
  desired_capacity          = local.run_application ? 1 : 0
  max_size                  = local.run_application ? 2 : 0
  vpc_zone_identifier       = var.app_subnets
  target_group_arns         = [aws_lb_target_group.app.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 300
  launch_template {
    id      = aws_launch_template.app.id
    version = tostring(aws_launch_template.app.latest_version)
  }
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 100
      max_healthy_percentage = 200
      instance_warmup        = 120
    }
  }
  dynamic "tag" {
    for_each = merge(var.tags, { Name = var.name })
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }
  depends_on = [aws_lb_listener.app, aws_iam_role_policy.runtime, aws_iam_role_policy_attachment.rehearsal_session_manager]
}
