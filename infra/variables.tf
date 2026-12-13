variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "test", "prod"], var.environment) && terraform.workspace == var.environment
    error_message = "Select dev, test or prod and supply the matching environment tfvars."
  }
}
variable "account_id" {
  type = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "Supply the expected 12-digit account ID."
  }
}
variable "region" {
  type    = string
  default = "ap-south-1"
}
variable "owner" {
  type    = string
  default = "campusstack-team"
}
variable "vpc_cidr" {
  type = string
}
variable "infrastructure_demo" {
  description = "Use a private HTTP listener for the rehearsal."
  type        = bool
  default     = false
}
variable "rehearsal_website" {
  description = "Run the website in private rehearsal mode and enable Session Manager port forwarding."
  type        = bool
  default     = false
  validation {
    condition     = !var.rehearsal_website || (var.infrastructure_demo && var.environment == "dev")
    error_message = "The private rehearsal website requires infrastructure_demo=true in Dev."
  }
}
variable "examiner_cidr" {
  description = "IPv4 network allowed to access the HTTPS listener."
  type        = string
  default     = null
  validation {
    condition     = var.infrastructure_demo || (can(cidrnetmask(var.examiner_cidr)) && try(tonumber(split("/", var.examiner_cidr)[1]) > 0, false))
    error_message = "Supply a restricted IPv4 CIDR, such as the examiner's public IP with /32."
  }
}
variable "certificate_arn" {
  description = "ACM certificate in the ALB region for the demo hostname."
  type        = string
  default     = null
  validation {
    condition     = var.infrastructure_demo || can(regex("^arn:[^:]+:acm:[^:]+:[0-9]{12}:certificate/.+$", var.certificate_arn))
    error_message = "Supply an ACM certificate ARN for an application deployment."
  }
}
variable "artifact_bucket" {
  description = "Private S3 release bucket supplied by the delivery stage."
  type        = string
  default     = null
  validation {
    condition     = (var.infrastructure_demo && !var.rehearsal_website) || try(length(trimspace(var.artifact_bucket)) > 0, false)
    error_message = "Supply a release bucket for an application deployment."
  }
}
variable "release_sha" {
  description = "Full Git commit SHA used in the immutable release object key."
  type        = string
  default     = null
  validation {
    condition     = (var.infrastructure_demo && !var.rehearsal_website) || can(regex("^[a-f0-9]{40}$", var.release_sha))
    error_message = "Supply a full lowercase Git commit SHA."
  }
}
