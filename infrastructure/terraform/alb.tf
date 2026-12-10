resource "aws_lb" "alb" {
  name               = "${local.name_prefix}-alb"
  load_balancer_type = "application"
  subnets            = [aws_subnet.devspace_subnet["web_subnet"].id, aws_subnet.devspace_subnet["web_green_subnet"].id, aws_subnet.devspace_subnet["cicd"].id]
  security_groups    = [aws_security_group.Sgalb.id]

  tags = {
    Environment = var.environment
  }

  enable_deletion_protection = false
  internal                   = false
}


resource "aws_lb_target_group" "alb-web-tg" {
  for_each    = local.app_target_group_environments
  name        = "${local.name_prefix}-${each.key}-tg"
  target_type = "instance"
  vpc_id      = aws_vpc.devspace_vpc.id
  protocol    = "HTTP"
  port        = 80

  health_check {
    enabled             = true
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    healthy_threshold   = 5
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_target_group_attachment" "alb-web-tga" {
  for_each         = local.active_app_environments
  target_group_arn = aws_lb_target_group.alb-web-tg[each.key].arn
  target_id        = aws_instance.vm-web[each.key].id
  port             = 80
}


resource "aws_lb_target_group" "alb-jenkins-tg" {
  name        = "${local.name_prefix}-jenkins-tg"
  target_type = "instance"
  vpc_id      = aws_vpc.devspace_vpc.id
  protocol    = "HTTP"
  port        = 8080

  health_check {
    enabled             = true
    path                = "/login"
    port                = "traffic-port"
    protocol            = "HTTP"
    healthy_threshold   = 5
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_target_group_attachment" "alb-jenkins-tga" {
  target_group_arn = aws_lb_target_group.alb-jenkins-tg.arn
  target_id        = aws_instance.vm-cicd["cicd"].id
  port             = 8080
}

resource "aws_lb_listener" "alb-listener" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = local.enable_app_routing ? "forward" : "fixed-response"

    dynamic "forward" {
      for_each = local.enable_app_routing ? [1] : []

      content {
        dynamic "target_group" {
          for_each = {
            for env, weight in var.traffic_weight :
            env => weight
            if contains(local.active_app_environments, env)
          }

          content {
            arn    = aws_lb_target_group.alb-web-tg[target_group.key].arn
            weight = target_group.value
          }
        }
      }
    }

    dynamic "fixed_response" {
      for_each = local.enable_app_routing ? [] : [1]

      content {
        content_type = "text/plain"
        message_body = "Application routing disabled"
        status_code  = "404"
      }
    }
  }
}

resource "aws_lb_listener_rule" "github-webhook" {
  for_each = var.enable_webhook ? {
    for index, cidrs in local.github_webhook_ip_groups :
    index => cidrs
  } : {}

  listener_arn = aws_lb_listener.alb-listener.arn
  priority     = 10 + tonumber(each.key)

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.alb-jenkins-tg.arn
  }

  condition {
    path_pattern {
      values = ["/github-webhook/"]
    }
  }

  condition {
    http_request_method {
      values = ["POST"]
    }
  }

  condition {
    source_ip {
      values = each.value
    }
  }
}

resource "aws_lb_listener_rule" "github-webhook-reject" {
  listener_arn = aws_lb_listener.alb-listener.arn
  priority     = 100

  action {
    type = "fixed-response"

    fixed_response {
        content_type = "text/plain"
        message_body = "Forbidden"
        status_code  = "403"
    }
  }

  condition {
    path_pattern {
      values = ["/github-webhook/"]
    }
  }
}