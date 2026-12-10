output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.devspace_vpc.id
}

output "subnets_ids" {
  description = "Map of public subnet IDs"

  value = {
    for key, subnet in aws_subnet.devspace_subnet :
    key => subnet.id
  }
}

output "internet_gateway_id" {
  description = "Internet Gateway ID"
  value       = aws_internet_gateway.devspace_igw.id
}

output "route_table_id" {
  description = "Route Table ID"
  value       = aws_route_table.devspace_rt.id
}

output "public_ip_vm_cicd" {
  description = "Public IPv4 addresses of CI/CD instances"

  value = {
    for name, instance in aws_instance.vm-cicd :
    name => instance.public_ip
  }
}

output "private_ip_vm_cicd" {
  description = "Private IPv4 addresses of CI/CD instances"

  value = {
    for name, instance in aws_instance.vm-cicd :
    name => instance.private_ip
  }
}

output "public_ip_vm_web" {
  description = "Public IPv4 addresses of web instances"

  value = {
    for env in var.active_environment :
    env => aws_instance.vm-web[env == "web" ? "blue" : env].public_ip
  }
}

output "private_ip_vm_web" {
  description = "Private IPv4 addresses of web instances"

  value = {
    for env in var.active_environment :
    env => aws_instance.vm-web[env == "web" ? "blue" : env].private_ip
  }
}

output "private_ip_vm_monitoring" {
  description = "Monitoring server private IP"
  value       = aws_instance.vm-monitoring.private_ip
}

output "public_ip_vm_monitoring" {
  description = "Monitoring server public IP"
  value       = aws_instance.vm-monitoring.public_ip
}

output "alb_dns_name" {
  description = "Public DNS name of the ALB"
  value       = aws_lb.alb.dns_name
}

output "alb_listener_arn" {
  description = "ARN of the ALB listener"
  value       = aws_lb_listener.alb-listener.arn
}

output "target_group_arn" {
  description = "ARNs of Blue and Green target groups"

  value = {
    for key, env in aws_lb_target_group.alb-web-tg :
    key => env.arn
  }
}

output "github_webhook_url" {
  description = "github webhook url"
  value       = var.enable_webhook ? "http://${aws_lb.alb.dns_name}/github-webhook/" : null
}