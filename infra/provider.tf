terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.55.0"
    }
  }

  backend "s3" {
    bucket       = "abdullahi-it-tools-terraform-state"
    key          = "it-tools/terraform.tfstate"
    region       = "us-west-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = var.aws_region
}