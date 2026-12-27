# A small machine to reach the database through. It has no public address and no open port. You come in
# through AWS Session Manager, which checks your AWS login and records who connected.

resource "aws_instance" "this" {
  ami                    = data.aws_ssm_parameter.image.insecure_value
  instance_type          = "t4g.nano"
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.this.id]
  iam_instance_profile   = aws_iam_instance_profile.this.name

  # Session Manager's agent is already on the image. It only has to be told that the way out is IPv6.
  user_data = <<-EOT
    #!/bin/bash
    echo '{ "Agent": { "Region": "${var.region}", "UseDualStackEndpoint": true } }' > /etc/amazon/ssm/amazon-ssm-agent.json
    systemctl restart amazon-ssm-agent
  EOT

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  # A newer image is no reason to replace a machine somebody may be connected through.
  lifecycle {
    ignore_changes = [ami]
  }

  tags = { Name = var.name }
}

# The latest Amazon Linux, as AWS publishes it.
data "aws_ssm_parameter" "image" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

# ---- What it may do -------------------------------------------------------------------------------

resource "aws_iam_role" "this" {
  name = var.name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# Just enough for Session Manager. AWS's ready-made policy for this also lets the machine read every
# password in Parameter Store.
resource "aws_iam_role_policy" "this" {
  name = "session-manager"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ssm:UpdateInstanceInformation",
        "ssmmessages:CreateControlChannel",
        "ssmmessages:CreateDataChannel",
        "ssmmessages:OpenControlChannel",
        "ssmmessages:OpenDataChannel",
      ]
      Resource = "*"
    }]
  })
}

resource "aws_iam_instance_profile" "this" {
  name = var.name
  role = aws_iam_role.this.name
}

# ---- What it may reach ----------------------------------------------------------------------------

resource "aws_security_group" "this" {
  name        = var.name
  description = "The bastion. Nothing connects to it over the network."
  vpc_id      = var.vpc_id

  tags = { Name = var.name }
}

# Any address, because Session Manager has no fixed ones. Encrypted connections only.
#trivy:ignore:AWS-0104
resource "aws_vpc_security_group_egress_rule" "session_manager" {
  security_group_id = aws_security_group.this.id
  description       = "Session Manager"
  cidr_ipv6         = "::/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "database" {
  security_group_id            = aws_security_group.this.id
  description                  = "The database"
  referenced_security_group_id = var.database_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_vpc_security_group_ingress_rule" "database_from_bastion" {
  security_group_id            = var.database_security_group_id
  description                  = "The bastion"
  referenced_security_group_id = aws_security_group.this.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}
