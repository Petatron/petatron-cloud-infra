terraform {
  required_version = ">= 1.12, < 2.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # The bucket name contains the account ID, so CI passes it with -backend-config.
  backend "s3" {
    key          = "stacks/staging/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      project   = "petatron"
      stack     = "staging"
      managedBy = "terraform"
    }
  }
}

data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy" "site_deploy_boundary" {
  name = "site-deploy-boundary"
}

module "site" {
  source = "../../modules/static-site"

  name     = "petatron-staging"
  hostname = "staging.petatron.com"
  noindex  = true

  # Turned on with the zone and certificate once petatron.com points at Route 53 (PW-8).
  domain_ready = false

  deploy_subject                  = "repo:Petatron@123859887/petatron-web@1514630939:environment:staging"
  deploy_permissions_boundary_arn = data.aws_iam_policy.site_deploy_boundary.arn
  github_oidc_provider_arn        = data.aws_iam_openid_connect_provider.github.arn
}

output "site" {
  value = module.site
}
