terraform {
  required_version = ">= 1.6"

  # Shared with linux101; separate key. Bucket lives in ap-south-2.
  backend "s3" {
    bucket       = "observability-tfstate-bucky-ind"
    region       = "ap-south-2"
    key          = "cka_lab/terraform.tfstate"
    use_lockfile = true
    encrypt      = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  profile = var.aws_profile
  region  = var.aws_region

  default_tags {
    tags = {
      Project = "cka-lab"
      Owner   = "gowtham"
    }
  }
}
