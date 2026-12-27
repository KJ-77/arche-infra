output "database_tunnel" {
  description = "Opens the database on localhost:5433, for as long as it runs. Needs the bastion."
  value = var.bastion ? join(" ", [
    "aws ssm start-session --region ${var.project.region} --target ${module.bastion[0].instance_id}",
    "--document-name AWS-StartPortForwardingSessionToRemoteHost",
    "--parameters host=${aws_db_instance.this.address},portNumber=5432,localPortNumber=5433",
  ]) : "The bastion is off. Set bastion = true in terraform.tfvars and apply."
}
