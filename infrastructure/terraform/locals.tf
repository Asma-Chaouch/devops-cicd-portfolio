locals {
  name_prefix = "${var.project_name}-${var.environment}"

  app_subnets = {
    blue  = aws_subnet.devspace_subnet["web_subnet"].id
    green = aws_subnet.devspace_subnet["web_green_subnet"].id
  }

  enable_alb = !contains(var.active_environment, "web")

  web_environments = local.enable_alb ? var.active_environment : toset(["blue"])


  cicd_instances = {
    cicd       = aws_security_group.Sgcicd.id
    automation = aws_security_group.Sgautomation.id
  }

}