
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

