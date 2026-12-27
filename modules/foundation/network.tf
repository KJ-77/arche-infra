# A private network. Nothing outside can start a connection into it: there is no internet gateway, and
# nothing in it has a public IPv4 address.

# Without a log of every connection: it costs money, and the gateway and the app already log each request.
#trivy:ignore:AWS-0178
resource "aws_vpc" "this" {
  cidr_block                       = "10.20.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = { Name = local.name }
}

# Two zones, because RDS insists on two even for a single server.
resource "aws_subnet" "private" {
  for_each = { a = 0, b = 1 }

  vpc_id                          = aws_vpc.this.id
  availability_zone               = "${var.project.region}${each.key}"
  cidr_block                      = cidrsubnet(aws_vpc.this.cidr_block, 8, each.value)
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.this.ipv6_cidr_block, 8, each.value)
  assign_ipv6_address_on_creation = true

  tags = { Name = "${local.name}-private-${each.key}", tier = "private" }
}

# The way out, over IPv6 only. It lets connections start from inside and never from outside, like a NAT
# gateway, but it's free. A service without IPv6 (Stripe, for one) can't be reached from here.
resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = local.name }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  route {
    ipv6_cidr_block        = "::/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.this.id
  }

  tags = { Name = "${local.name}-private" }
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

# Every VPC comes with a group that lets its members talk to each other. Emptied, so that forgetting to
# choose a group gives access to nothing.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id
}

# ---- Who may talk to whom -------------------------------------------------------------------------

resource "aws_security_group" "functions" {
  name        = "${local.name}-functions"
  description = "The functions. Nothing connects to them over the network."
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${local.name}-functions" }
}

# Any address, because AWS and the services an app uses have no fixed ones. Encrypted connections only.
#trivy:ignore:AWS-0104
resource "aws_vpc_security_group_egress_rule" "functions_to_internet" {
  security_group_id = aws_security_group.functions.id
  description       = "AWS and other services, encrypted"
  cidr_ipv6         = "::/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "functions_to_database" {
  security_group_id            = aws_security_group.functions.id
  description                  = "The database"
  referenced_security_group_id = aws_security_group.database.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_security_group" "database" {
  name        = "${local.name}-database"
  description = "The database. It answers the functions, and the bastion while there is one."
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${local.name}-database" }
}

resource "aws_vpc_security_group_ingress_rule" "database_from_functions" {
  security_group_id            = aws_security_group.database.id
  description                  = "The functions"
  referenced_security_group_id = aws_security_group.functions.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}
