
resource "aws_security_group" "Sgmonitoring" {
  name        = "${local.name_prefix}-monitoring"
  description = "vm-monitoring"
  vpc_id      = aws_vpc.devspace_vpc.id
}

resource "aws_vpc_security_group_ingress_rule" "monitoring_ssh_rule" {
  description                  = "SSH from vm-cicd"
  security_group_id            = aws_security_group.Sgmonitoring.id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  referenced_security_group_id = aws_security_group.Sgcicd.id
}

resource "aws_vpc_security_group_ingress_rule" "monitoring_ssh_automation_rule" {
  description = "SSH from vm-automation"
  security_group_id = aws_security_group.Sgmonitoring.id
  ip_protocol = "tcp"
  from_port = 22
  to_port = 22
  referenced_security_group_id = aws_security_group.Sgautomation.id
  
}