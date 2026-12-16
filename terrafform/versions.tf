terraform {
  # Select backend configuration with init -backend-config=state/dev.hcl.
  backend "local" {}

  required_version = "~> 1.14.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
