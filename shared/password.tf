# The Postgres server's first login. Terraform makes its password once and hands it over without writing it to
# the state or the plan. To replace it, raise the version by one.

ephemeral "random_password" "master" {
  length  = 40
  special = false
}

resource "aws_ssm_parameter" "master_password" {
  name             = "/${module.project.name}/shared/database/master-password"
  description      = "The Postgres server's first login. Only the migrator uses it."
  type             = "SecureString"
  value_wo         = ephemeral.random_password.master.result
  value_wo_version = 1
}

# Read back from where it's kept, so the server gets the stored one even if an apply stops halfway.
ephemeral "aws_ssm_parameter" "master_password" {
  arn = aws_ssm_parameter.master_password.arn
}
