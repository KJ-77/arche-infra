variable "name" {
  type = string
}

variable "region" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "database_security_group_id" {
  description = "Gets a rule that lets the bastion in, which goes away with the bastion."
  type        = string
}
