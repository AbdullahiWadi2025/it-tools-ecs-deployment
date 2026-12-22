terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.55.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# CloudFront custom domain ACM certificates MUST live in us-east-1
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}
