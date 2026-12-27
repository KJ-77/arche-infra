# The way in to look at the data, on the same pretend AWS. This one goes through the motions of an apply, because
# the command it checks contains ids that only exist afterwards. Nothing real is contacted.

mock_provider "aws" {
  mock_resource "aws_vpc" {
    defaults = { ipv6_cidr_block = "2001:db8:1234:5600::/56" }
  }
}

run "the_bastion_comes_with_a_command_to_reach_the_database" {
  command = apply

  module {
    source = "../modules/foundation"
  }

  variables {
    project                 = { name = "arche", region = "eu-central-1" }
    master_password         = "made-up"
    master_password_version = 1
    bastion                 = true
    protected               = false
    instance_class          = "db.t4g.micro"
  }

  assert {
    condition = output.database_tunnel == join(" ", [
      "aws ssm start-session --region eu-central-1 --target ${module.bastion[0].instance_id}",
      "--document-name AWS-StartPortForwardingSessionToRemoteHost",
      "--parameters host=${aws_db_instance.this.address},portNumber=5432,localPortNumber=5433",
    ])
    error_message = "There is no bastion, or no command to reach the database through it."
  }
}
