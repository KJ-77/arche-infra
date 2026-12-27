# One small Postgres server with a database per environment. The migrator function creates those, along with
# their logins. This only makes the server and its first login.

locals {
  master_user = "${local.name}_master"
}

resource "aws_db_subnet_group" "this" {
  name       = local.name
  subnet_ids = [for subnet in aws_subnet.private : subnet.id]
}

resource "aws_db_parameter_group" "this" {
  name   = "${local.name}-postgres18"
  family = "postgres18"

  # Logs every query that takes over a second.
  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }
}

# Logins use passwords, not IAM tokens: AWS asks for 300 to 1000 MiB of spare memory for those, and this
# server has 1 GiB.
#trivy:ignore:AWS-0176
resource "aws_db_instance" "this" {
  identifier     = local.name
  engine         = "postgres"
  engine_version = "18"
  instance_class = var.instance_class

  storage_type          = "gp3"
  allocated_storage     = 20
  max_allocated_storage = 50
  storage_encrypted     = true

  username            = local.master_user
  password_wo         = var.master_password
  password_wo_version = var.master_password_version

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.database.id]
  parameter_group_name   = aws_db_parameter_group.this.name
  publicly_accessible    = false

  # In UTC, so early morning in Beirut.
  backup_retention_period    = 7
  backup_window              = "01:00-02:00"
  maintenance_window         = "sun:02:30-sun:03:30"
  auto_minor_version_upgrade = true
  copy_tags_to_snapshot      = true

  # AWS itself refuses to delete the server while this is on, whoever asks. Even after that, a last
  # snapshot is kept.
  deletion_protection       = var.protected
  skip_final_snapshot       = !var.protected
  final_snapshot_identifier = "${local.name}-final"
}
