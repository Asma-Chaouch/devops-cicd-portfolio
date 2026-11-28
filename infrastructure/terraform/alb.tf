resource "aws_lb" "alb" {
  count              = local.enable_alb ? 1 : 0
  name               = "${local.name_prefix}-alb"
  load_balancer_type = "application"
  subnets            = [aws_subnet.devspace_subnet["web_subnet"].id, aws_subnet.devspace_subnet["web_green_subnet"].id]
  security_groups    = [aws_security_group.Sgalb.id]

  tags = {
    Environment = var.environment
  }

  enable_deletion_protection = false
  internal                   = false
}

resource "aws_lb_target_group" "alb-tg" {
  for_each    = local.enable_alb ? toset(["blue", "green"]) : toset([])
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

resource "aws_lb_target_group_attachment" "alb-tga" {
  for_each         = local.enable_alb ? local.web_environments : toset([])
  target_group_arn = aws_lb_target_group.alb-tg[each.key].arn
  target_id        = aws_instance.vm-web[each.key].id
  port             = 80
}

resource "aws_lb_listener" "alb-listener" {
  count             = local.enable_alb ? 1 : 0
  load_balancer_arn = aws_lb.alb[0].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "forward"

    forward {
      dynamic "target_group" {
        for_each = var.traffic_weight

        content {
          arn    = aws_lb_target_group.alb-tg[target_group.key].arn
          weight = target_group.value
        }
      }
    }
  }
}