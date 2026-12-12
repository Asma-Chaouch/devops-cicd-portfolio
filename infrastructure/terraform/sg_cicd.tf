
resource "aws_security_group" "Sgcicd" {
  name        = "${local.name_prefix}-cicd"
  description = "vm-cicd"
  vpc_id      = aws_vpc.devspace_vpc.id
}

resource "aws_vpc_security_group_ingress_rule" "cicd_ssh_rule" {
  description       = "SSH from admin IP"
  security_group_id = aws_security_group.Sgcicd.id
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = "${var.my_ip}/32"
}

resource "aws_vpc_security_group_ingress_rule" "cicd_node_exporter_rule" {
  description                  = "Node Exporter metrics from monitoring"
  security_group_id            = aws_security_group.Sgcicd.id
  ip_protocol                  = "tcp"
  from_port                    = 9100
  to_port                      = 9100
  referenced_security_group_id = aws_security_group.Sgmonitoring.id
}

resource "aws_vpc_security_group_ingress_rule" "cicd_jenkins_rule" {
  description                  = "Jenkins WebSocket from automation"
  security_group_id            = aws_security_group.Sgcicd.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
  referenced_security_group_id = aws_security_group.Sgautomation.id
}

resource "aws_vpc_security_group_ingress_rule" "jenkins_from_alb" {
  description                  = "Jenkins HTTP from ALB"
  security_group_id            = aws_security_group.Sgcicd.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
  referenced_security_group_id = aws_security_group.Sgalb.id

}