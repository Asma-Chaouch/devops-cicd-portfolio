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
    for name, instance in aws_instance.vm-web :
    name => instance.public_ip
  }
}

output "private_ip_vm_web" {
  description = "Private IPv4 addresses of web instances"

  value = {
    for name, instance in aws_instance.vm-web :
    name => instance.private_ip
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

output "web_instance_ids" {
  description = "IDs of application EC2 instances"

  value = {
    for name, instance in aws_instance.vm-web :
    name => instance.id
  }
}

output "cicd_instance_ids" {
  description = "IDs of CI/CD instances"

  value = {
    for name, instance in aws_instance.vm-cicd :
    name => instance.id
  }
}

output "monitoring_instance_id" {
  description = "Monitoring EC2 instance ID"
  value       = aws_instance.vm-monitoring.id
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
  value       = "http://${aws_lb.alb.dns_name}/github-webhook/"
}

output "deployment_config" {
  description = "Last applied application deployment configuration"

  value = {
    provisioned_instances  = var.provisioned_instances
    target_group_instances = var.target_group_instances
    traffic_weight         = var.traffic_weight
  }
}