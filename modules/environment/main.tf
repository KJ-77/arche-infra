# One environment of the app: sign-in, two functions, the gateway in front of them, and the role GitHub
# deploys with. Staging and production are both made from this, so what worked in one works in the other.

locals {
  name = "${var.project.name}-${var.environment}"

  # Addresses are put together here instead of read from the resources, so that a plan and the tests can show
  # every permission in full.
  account = "${var.project.region}:${var.project.account_id}"
  secrets = "arn:aws:ssm:${local.account}:parameter/${var.project.name}"

  functions = {
    # Answers requests. Its database login can only read and write rows.
    api = {
      memory    = 1024
      timeout   = 15
      variables = {}
      secrets = [
        { Action = "ssm:GetParameter", Resource = ["${local.secrets}/${var.environment}/database/app-password"] },
      ]
    }

    # The only thing that changes databases. Every release calls it before the new code goes live.
    migrator = {
      memory  = 512
      timeout = 120
      variables = {
        DATABASE_MASTER_USER = data.aws_db_instance.this.master_username
        APP_CONNECTIONS      = var.app_connections
      }
      secrets = [
        {
          Action = "ssm:GetParameter"
          Resource = [
            "${local.secrets}/shared/database/master-password",
            "${local.secrets}/${var.environment}/database/*",
          ]
        },
        { Action = "ssm:PutParameter", Resource = ["${local.secrets}/${var.environment}/database/*"] },
      ]
    }
  }
}

# What the `shared` folder made, found by name. The folders share nothing else, not even their state.
data "aws_db_instance" "this" {
  db_instance_identifier = var.project.name
}

data "aws_vpc" "this" {
  tags = { Name = var.project.name }
}

data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.this.id]
  }

  tags = { tier = "private" }
}

data "aws_security_group" "functions" {
  vpc_id = data.aws_vpc.this.id
  name   = "${var.project.name}-functions"
}
