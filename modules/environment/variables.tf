variable "project" {
  description = "The project's settings, straight from the project folder."
  type = object({
    name       = string
    region     = string
    account_id = string
    api_repository = object({
      owner    = string
      owner_id = number
      name     = string
      id       = number
    })
  })

  validation {
    condition     = var.project.api_repository.id > 0 && var.project.api_repository.owner_id > 0
    error_message = "Fill in api_repository's ids in project/outputs.tf. Without them nobody can deploy."
  }
}

variable "environment" {
  description = "Becomes part of every name, and of the database's."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{0,24}$", var.environment))
    error_message = "Use up to 25 lowercase letters and digits: a database gets this name."
  }
}

variable "workflow" {
  description = "The one workflow file in the API's repo that may deploy here."
  type        = string
}

variable "web_origins" {
  description = "Where the web app runs. Browsers refuse the API's answers anywhere else."
  type        = list(string)

  validation {
    condition     = !contains(var.web_origins, "*")
    error_message = "Name the addresses. A star would let any website call the API as its visitor."
  }
}

variable "app_connections" {
  description = "How many database connections the API may hold here. Both environments share about 80."
  type        = number
}

variable "protected" {
  description = "Refuse to delete the users. Off only where losing them is fine."
  type        = bool
  default     = true
}
