# What staging and production have in common. The contents are in modules/foundation, where the tests can reach
# them.

module "project" {
  source = "../project"
}

provider "aws" {
  region              = module.project.region
  allowed_account_ids = [module.project.account_id]

  default_tags {
    tags = { project = module.project.name, folder = "shared" }
  }
}

module "foundation" {
  source = "../modules/foundation"

  project                 = module.project
  bastion                 = var.bastion
  instance_class          = var.instance_class
  protected               = var.protected
  master_password         = ephemeral.aws_ssm_parameter.master_password.value
  master_password_version = aws_ssm_parameter.master_password.value_wo_version
}

output "database_tunnel" {
  description = "Opens the database on localhost:5433, for as long as it runs. Needs the bastion."
  value       = module.foundation.database_tunnel
}
