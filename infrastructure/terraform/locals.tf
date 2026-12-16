locals {
  name_prefix = "${var.project_name}-${var.environment}"

  app_subnets = {
    web_instance_a = aws_subnet.devspace_subnet["web_subnet"].id
    web_instance_b = aws_subnet.devspace_subnet["web_green_subnet"].id
  }

  app_target_group_environments = toset(["blue", "green"])

  cicd_instances = {
    cicd       = aws_security_group.Sgcicd.id
    automation = aws_security_group.Sgautomation.id
  }

  github_webhook_ip_groups = chunklist(var.github_hook_cidrs, 3)
}