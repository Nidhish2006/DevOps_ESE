terraform {
  required_version = "= 1.14.7"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    key                  = "workload/terraform.tfstate"
    workspace_key_prefix = "environments"
    encrypt              = true
  }
}
