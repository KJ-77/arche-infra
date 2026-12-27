variable "project" {
  description = "The project's settings, straight from the project folder."
  type = object({
    name   = string
    region = string
  })
}

variable "master_password" {
  description = "The server's first login. Never written to the state or the plan."
  type        = string
  ephemeral   = true
}

variable "master_password_version" {
  description = "Tells Terraform that the password changed, because it can't look at it."
  type        = number
}

variable "bastion" {
  description = "A small machine for reaching the database from DBeaver, pgAdmin or Drizzle Studio."
  type        = bool
}

variable "instance_class" {
  description = "The size of the Postgres server, which both environments share."
  type        = string
}

variable "protected" {
  description = "Refuse to delete the database. Off only for a trial that gets thrown away."
  type        = bool
}
