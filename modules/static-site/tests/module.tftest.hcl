# Plans against a mocked provider, so no AWS access is needed.
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  name                            = "example-staging"
  hostname                        = "staging.example.com"
  redirect_hostnames              = ["www.example.com"]
  deploy_subject                  = "repo:o@1/r@2:environment:staging"
  deploy_permissions_boundary_arn = "arn:aws:iam::123456789012:policy/terraform/b"
  github_oidc_provider_arn        = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
}

run "before_the_domain_arrives" {
  command = plan

  assert {
    condition     = length(aws_cloudfront_distribution.site.aliases) == 0
    error_message = "No hostnames may be attached before the domain is ready."
  }

  assert {
    condition     = length(aws_route53_record.site) == 0
    error_message = "No DNS records may be created before the domain is ready."
  }
}

run "with_the_domain" {
  command = plan

  variables {
    domain_ready    = true
    zone_id         = "Z123"
    certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/x"
  }

  assert {
    condition     = aws_cloudfront_distribution.site.aliases == toset(["staging.example.com", "www.example.com"])
    error_message = "Both hostnames must be attached."
  }

  assert {
    condition     = length(aws_route53_record.site) == 4
    error_message = "Each hostname needs an A and an AAAA record."
  }
}

run "domain_needs_a_zone_and_certificate" {
  command = plan

  variables {
    domain_ready = true
  }

  expect_failures = [var.zone_id, var.certificate_arn]
}

run "stays_inside_the_free_plan" {
  command = plan

  assert {
    condition     = length(aws_wafv2_web_acl.site.rule) <= 5
    error_message = "The Free plan allows 5 WAF rules."
  }

  assert {
    condition     = length(aws_cloudfront_distribution.site.ordered_cache_behavior) + 1 <= 5
    error_message = "The Free plan allows 5 cache behaviors."
  }
}

run "staging_can_be_hidden_from_search" {
  command = plan

  variables {
    noindex = true
  }

  assert {
    condition     = strcontains(aws_cloudfront_function.viewer_response.code, "noindex")
    error_message = "The noindex header is missing."
  }
}
