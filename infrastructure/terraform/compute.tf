data "aws_ami" "ubuntu" {
  most_recent = true
  # Canonical's official account; filters out look-alike community AMIs.
  owners = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

resource "aws_key_pair" "kp-cicd" {
  key_name   = "${var.project_name}-cicd-key"
  public_key = file(pathexpand(var.key_path_cicd))
}

resource "aws_instance" "vm-cicd" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.devspace_subnet["cicd"].id
  vpc_security_group_ids      = [aws_security_group.Sgcicd.id]
  key_name                    = aws_key_pair.kp-cicd.key_name
  associate_public_ip_address = true

  root_block_device {
    volume_size           = 30
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tags = {
    Name = "${local.name_prefix}-cicd"
  }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_key_pair" "kp-web" {
  key_name   = "${var.project_name}-web-key"
  public_key = file(pathexpand(var.key_path_web))
}

resource "aws_instance" "vm-web" {
  for_each                    = local.web_environments
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = local.app_subnets[each.key]
  vpc_security_group_ids      = [aws_security_group.Sgweb.id]
  key_name                    = aws_key_pair.kp-web.key_name
  associate_public_ip_address = true

  root_block_device {
    volume_size           = 15
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tags = merge(
    {
      Name = local.enable_alb ? "${local.name_prefix}-${each.key}-web" : "${local.name_prefix}-web"
    },
    local.enable_alb ? {
      Deployment = each.key
    } : {}
  )

  lifecycle {
    ignore_changes = [ami]
  }
}



resource "aws_key_pair" "kp-monitoring" {
  key_name   = "${var.project_name}-monitoring-key"
  public_key = file(pathexpand(var.key_path_monitoring))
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