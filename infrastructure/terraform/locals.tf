locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

locals {
  app_subnets = {
    blue  = aws_subnet.devspace_subnet["web_subnet"].id
    green = aws_subnet.devspace_subnet["web_green_subnet"].id
  }
}