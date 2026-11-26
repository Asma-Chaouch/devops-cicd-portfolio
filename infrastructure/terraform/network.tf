resource "aws_vpc" "devspace_vpc" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = {
    "Name" = "${local.name_prefix}-vpc"
  }
}

resource "aws_subnet" "devspace_subnet" {
  for_each                = var.subnets
  vpc_id                  = aws_vpc.devspace_vpc.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = true
  tags = {
    "Name" = "${local.name_prefix}-${each.key}-subnet"
  }
}

resource "aws_internet_gateway" "devspace_igw" {
  vpc_id = aws_vpc.devspace_vpc.id
  tags = {
    "Name" = "${var.project_name}-igw"
  }
}

resource "aws_route_table" "devspace_rt" {
  vpc_id = aws_vpc.devspace_vpc.id
  tags = {
    Name = "${local.name_prefix}-rt"
  }
}

resource "aws_route" "devspace-route" {
  route_table_id         = aws_route_table.devspace_rt.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.devspace_igw.id

}

resource "aws_route_table_association" "cicd-rta" {
  for_each       = var.subnets
  route_table_id = aws_route_table.devspace_rt.id
  subnet_id      = aws_subnet.devspace_subnet[each.key].id
}



