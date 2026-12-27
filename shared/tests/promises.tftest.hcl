# What the shared part promises, checked without an AWS account: the provider is a stand-in that makes up ids.

mock_provider "aws" {
  override_during = plan

  mock_resource "aws_vpc" {
    defaults = { ipv6_cidr_block = "2001:db8:1234:5600::/56" }
  }
}

# These look at modules/foundation itself, with a made-up password. The real one is never written down, and a
# test can't imitate that.
variables {
  project                 = { name = "arche", region = "eu-central-1" }
  master_password         = "made-up"
  master_password_version = 1
  bastion                 = false
  protected               = true
  instance_class          = "db.t4g.micro"
}

run "the_database_is_private_encrypted_and_hard_to_lose" {
  command = plan

  module {
    source = "../modules/foundation"
  }

  assert {
    condition     = !aws_db_instance.this.publicly_accessible && aws_db_instance.this.storage_encrypted
    error_message = "The database is reachable from the internet, or not encrypted."
  }

  assert {
    condition = alltrue([
      aws_db_instance.this.deletion_protection,
      !aws_db_instance.this.skip_final_snapshot,
      aws_db_instance.this.backup_retention_period >= 7,
    ])
    error_message = "The database can be deleted by mistake, or has too few backups."
  }
}

run "only_the_functions_can_connect_to_it" {
  command = plan

  module {
    source = "../modules/foundation"
  }

  assert {
    condition = alltrue([
      aws_vpc_security_group_ingress_rule.database_from_functions.cidr_ipv4 == null,
      aws_vpc_security_group_ingress_rule.database_from_functions.cidr_ipv6 == null,
      aws_vpc_security_group_ingress_rule.database_from_functions.from_port == 5432,
      aws_vpc_security_group_ingress_rule.database_from_functions.to_port == 5432,
    ])
    error_message = "The database accepts connections from an address range."
  }

  assert {
    condition     = length(module.bastion) == 0
    error_message = "The bastion is on by default."
  }
}
