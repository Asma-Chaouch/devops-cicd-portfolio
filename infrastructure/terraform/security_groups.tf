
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


resource "aws_security_group" "Sgalb" {
  name        = "${local.name_prefix}-loadbalancer"
  description = "sg-alb: Load Balancer"
  vpc_id      = aws_vpc.devspace_vpc.id
}

resource "aws_vpc_security_group_ingress_rule" "alb_http_rule" {
  description       = "HTTP from the Internet"
  security_group_id = aws_security_group.Sgalb.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "allow_all" {
  for_each = {
    alb        = aws_security_group.Sgalb.id
    cicd       = aws_security_group.Sgcicd.id
    web        = aws_security_group.Sgweb.id
    monitoring = aws_security_group.Sgmonitoring.id
  }

  description       = "All outbound IPv4 traffic"
  security_group_id = each.value
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}


