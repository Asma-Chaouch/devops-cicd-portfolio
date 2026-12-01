resource "aws_vpc_security_group_egress_rule" "allow_all" {
  for_each = {
    alb        = aws_security_group.Sgalb.id
    cicd       = aws_security_group.Sgcicd.id
    automation = aws_security_group.Sgautomation.id
    web        = aws_security_group.Sgweb.id
    monitoring = aws_security_group.Sgmonitoring.id
  }

  description       = "All outbound IPv4 traffic"
  security_group_id = each.value
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}


