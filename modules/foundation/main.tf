# What staging and production have in common: one private network, and one Postgres server in it.

locals {
  name = var.project.name
}

# Off, it costs nothing and nothing of it exists.
module "bastion" {
  source = "../bastion"
  count  = var.bastion ? 1 : 0

  name                       = "${local.name}-bastion"
  region                     = var.project.region
  vpc_id                     = aws_vpc.this.id
  subnet_id                  = aws_subnet.private["a"].id
  database_security_group_id = aws_security_group.database.id
}
