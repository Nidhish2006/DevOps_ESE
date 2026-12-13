variable "region" {
  description = "AWS region selected by the team for the backend."
  type        = string
}

variable "account_id" {
  description = "Expected AWS account. The provider rejects credentials for any other account."
  type        = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "Supply the 12-digit AWS account ID as a string."
  }
}

variable "owner" {
  description = "Non-sensitive team identifier for resource ownership tags."
  type        = string
  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "Supply a team identifier."
  }
}
