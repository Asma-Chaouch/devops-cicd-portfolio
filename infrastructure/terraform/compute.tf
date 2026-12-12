resource "aws_instance" "vm-cicd" {
  for_each                    = local.cicd_instances
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.devspace_subnet["cicd"].id
  vpc_security_group_ids      = [each.value]
  key_name                    = aws_key_pair.kp-cicd.key_name
  associate_public_ip_address = true

  root_block_device {
    volume_size           = 15
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
    kms_key_id            = data.aws_kms_key.ebs.arn
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tags = {
    Name = "${local.name_prefix}-${each.key}"
  }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_instance" "vm-web" {
  for_each                    = local.web_environments
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = local.app_subnets[each.key]
  vpc_security_group_ids      = [aws_security_group.Sgweb.id]
  key_name                    = aws_key_pair.kp-web.key_name
  associate_public_ip_address = true

  user_data = <<-EOF
    #cloud-config
    ssh_authorized_keys:
      - ${trimspace(file(pathexpand(var.key_path_deploy)))}
  EOF

  root_block_device {
    volume_size           = 15
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
    kms_key_id            = data.aws_kms_key.ebs.arn
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tags = merge(
    {
      Name = local.enable_app_routing ? "${local.name_prefix}-${each.key}-web" : "${local.name_prefix}-web"
    },
    local.enable_app_routing ? {
      Deployment = each.key
    } : {}
  )

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_instance" "vm-monitoring" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.devspace_subnet["cicd"].id
  vpc_security_group_ids      = [aws_security_group.Sgmonitoring.id]
  key_name                    = aws_key_pair.kp-monitoring.key_name
  associate_public_ip_address = true

  root_block_device {
    volume_size           = 15
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
    kms_key_id            = data.aws_kms_key.ebs.arn
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tags = {
    Name = "${local.name_prefix}-monitoring"
  }

  lifecycle {
    ignore_changes = [ami]
  }
}