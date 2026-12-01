
resource "aws_security_group" "Sgautomation" {
  name        = "${local.name_prefix}-automation"
  description = "vm-automation"
  vpc_id      = aws_vpc.devspace_vpc.id
}

resource "aws_vpc_security_group_ingress_rule" "automation_ssh_rule" {
  description                  = "SSH from cicd instance"
  security_group_id            = aws_security_group.Sgautomation.id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  referenced_security_group_id = aws_security_group.Sgcicd.id
}

resource "aws_vpc_security_group_ingress_rule" "automation_node_exporter_rule" {
  description                  = "Node Exporter metrics from monitoring"
  security_group_id            = aws_security_group.Sgautomation.id
  ip_protocol                  = "tcp"
  from_port                    = 9100
  to_port                      = 9100
  referenced_security_group_id = aws_security_group.Sgmonitoring.id
}
