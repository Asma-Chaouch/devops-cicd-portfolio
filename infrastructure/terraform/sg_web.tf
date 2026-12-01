resource "aws_security_group" "Sgweb" {
  name        = "${local.name_prefix}-web"
  description = "vm-web: public website"
  vpc_id      = aws_vpc.devspace_vpc.id
}

resource "aws_vpc_security_group_ingress_rule" "web_ssh_rule" {
  description                  = "SSH from Sgcicd"
  security_group_id            = aws_security_group.Sgweb.id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  referenced_security_group_id = aws_security_group.Sgcicd.id
}


resource "aws_vpc_security_group_ingress_rule" "web_http_rule" {
  description                  = "HTTP from the load balancer"
  security_group_id            = aws_security_group.Sgweb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.Sgalb.id
}

resource "aws_vpc_security_group_ingress_rule" "web_http_cicd_rule" {
  description                  = "HTTP smoke tests from CI/CD"
  security_group_id            = aws_security_group.Sgweb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.Sgcicd.id
}

resource "aws_vpc_security_group_ingress_rule" "web_ssh_automation_rule" {
  description                  = "SSH deployment from automation"
  security_group_id            = aws_security_group.Sgweb.id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  referenced_security_group_id = aws_security_group.Sgautomation.id
}

resource "aws_vpc_security_group_ingress_rule" "web_http_automation_rule" {
  description                  = "HTTP smoke tests from automation"
  security_group_id            = aws_security_group.Sgweb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.Sgautomation.id
}

resource "aws_vpc_security_group_ingress_rule" "web_node_exporter_rule" {
  description                  = "node_exporter metrics from monitoring"
  security_group_id            = aws_security_group.Sgweb.id
  ip_protocol                  = "tcp"
  from_port                    = 9100
  to_port                      = 9100
  referenced_security_group_id = aws_security_group.Sgmonitoring.id
}

resource "aws_vpc_security_group_ingress_rule" "web_cadvisor_rule" {
  description                  = "Allow cAdvisor scraping from monitoring server"
  security_group_id            = aws_security_group.Sgweb.id
  ip_protocol                  = "tcp"
  from_port                    = 8081
  to_port                      = 8081
  referenced_security_group_id = aws_security_group.Sgmonitoring.id
}
