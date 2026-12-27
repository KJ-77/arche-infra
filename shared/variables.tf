variable "bastion" {
  description = "A small machine for reaching the database from DBeaver, pgAdmin or Drizzle Studio."
  type        = bool
  default     = false
}

variable "instance_class" {
  description = "The size of the Postgres server, which both environments share."
  type        = string
  default     = "db.t4g.micro"
}

variable "protected" {
  description = "Refuse to delete the database. Off only for a trial that gets thrown away."
  type        = bool
  default     = true
}
