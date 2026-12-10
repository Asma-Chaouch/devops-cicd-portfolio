locals {
  name_prefix = "${var.project_name}-${var.environment}"

  app_subnets = {
    blue  = aws_subnet.devspace_subnet["web_subnet"].id
    green = aws_subnet.devspace_subnet["web_green_subnet"].id
  }

  # Permanent application Target Groups
  app_target_group_environments = toset(["blue", "green"])

  # Enable application routing in Blue/Green modes
  enable_app_routing = !contains(var.active_environment, "web")

  # Application EC2 instances to provision
  web_environments = local.enable_app_routing ? var.active_environment : toset(["blue"])

  # Environments attached to the ALB
  active_app_environments = local.enable_app_routing ? var.active_environment : toset([])

  cicd_instances = {
    cicd       = aws_security_group.Sgcicd.id
    automation = aws_security_group.Sgautomation.id
  }

  github_webhook_ip_groups = chunklist(var.github_hook_cidrs, 3)
}