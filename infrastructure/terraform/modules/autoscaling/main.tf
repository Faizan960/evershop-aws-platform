variable "project_name" { type = string }
variable "app_subnet_ids" { type = list(string) }
variable "app_security_group_id" { type = string }
variable "ecs_instance_profile_arn" { type = string }
variable "ecs_cluster_name" { type = string }
variable "alb_arn_suffix" { type = string }
variable "blue_tg_arn" { type = string }
variable "blue_tg_arn_suffix" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}

# EverShop minimum: 2 vCPU, 2 GB RAM.
# t3.small (2 vCPU, 2 GiB) is the absolute minimum but leaves no headroom after
# ECS agent (~150 MB) and OS (~300 MB) overhead. t3.medium (2 vCPU, 4 GiB) is
# the recommended lab instance. t3.small kept as a Spot diversification override.
# t3.micro (1 vCPU, 1 GiB) is REMOVED — does not meet EverShop requirements.
# t3a.micro is REMOVED for the same reason.

data "aws_ssm_parameter" "ecs_ami" {
  name = "/aws/service/ecs/optimized-ami/amazon-linux-2023/recommended/image_id"
}

resource "aws_launch_template" "ecs" {
  name_prefix   = "${var.project_name}-ecs-"
  image_id      = data.aws_ssm_parameter.ecs_ami.value
  instance_type = "c7i-flex.large" # 2 vCPU, 4 GiB, x86_64, Free-Tier eligible

  iam_instance_profile {
    arn = var.ecs_instance_profile_arn
  }

  vpc_security_group_ids = [var.app_security_group_id]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  user_data = base64encode(<<-EOF
    #!/bin/bash
    echo "ECS_CLUSTER=${var.ecs_cluster_name}" >> /etc/ecs/ecs.config
    echo "ECS_RESERVED_MEMORY=256" >> /etc/ecs/ecs.config
  EOF
  )
  tags = var.tags
}

resource "aws_autoscaling_group" "ecs" {
  name                      = "${var.project_name}-ecs-asg"
  vpc_zone_identifier       = var.app_subnet_ids
  min_size                  = 1
  max_size                  = 4
  desired_capacity          = 1
  health_check_type         = "EC2"
  health_check_grace_period = 300

  mixed_instances_policy {
    instances_distribution {
      on_demand_base_capacity                  = 1
      on_demand_percentage_above_base_capacity = 25
      spot_allocation_strategy                 = "price-capacity-optimized"
    }
    launch_template {
      launch_template_specification {
        launch_template_id = aws_launch_template.ecs.id
        version            = "$Latest"
      }
      # Both overrides are x86_64 and Free-Tier eligible in ap-south-1
      override { instance_type = "c7i-flex.large" } # 2 vCPU, 4 GiB
      override { instance_type = "t3.small" }       # 2 vCPU, 2 GiB — Spot fallback
    }
  }

  initial_lifecycle_hook {
    name                 = "warmup-and-db-migration"
    default_result       = "CONTINUE"
    heartbeat_timeout    = 120
    lifecycle_transition = "autoscaling:EC2_INSTANCE_LAUNCHING"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-ecs-node"
    propagate_at_launch = true
  }
}

resource "aws_autoscaling_policy" "cpu" {
  name                   = "${var.project_name}-cpu-target"
  autoscaling_group_name = aws_autoscaling_group.ecs.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 60.0
  }
}

resource "aws_autoscaling_attachment" "blue" {
  autoscaling_group_name = aws_autoscaling_group.ecs.id
  lb_target_group_arn    = var.blue_tg_arn
}

resource "aws_autoscaling_policy" "alb_requests" {
  name                   = "${var.project_name}-alb-req-target"
  autoscaling_group_name = aws_autoscaling_group.ecs.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ALBRequestCountPerTarget"
      resource_label         = "${var.alb_arn_suffix}/${var.blue_tg_arn_suffix}"
    }
    target_value = 100.0
  }

  depends_on = [aws_autoscaling_attachment.blue]
}

output "asg_name" { value = aws_autoscaling_group.ecs.name }
