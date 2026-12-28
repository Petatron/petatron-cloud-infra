locals {
  hostnames = concat([var.hostname], var.redirect_hostnames)

  security_headers = merge(
    {
      "strict-transport-security" = "max-age=${var.hsts_max_age}"
      "content-security-policy"   = var.content_security_policy
      "x-content-type-options"    = "nosniff"
      "x-frame-options"           = "DENY"
      "referrer-policy"           = "strict-origin-when-cross-origin"
      "permissions-policy"        = "camera=(), geolocation=(), microphone=()"
    },
    var.noindex ? { "x-robots-tag" = "noindex, nofollow" } : {},
  )

  # Files that must never be served stale.
  uncached_paths = ["/health.html", "/release.json"]
}

resource "aws_cloudfront_origin_access_control" "site" {
  name                              = var.name
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# On a flat-rate plan a function belongs to exactly one distribution.
resource "aws_cloudfront_function" "viewer_request" {
  name    = "${var.name}-viewer-request"
  runtime = "cloudfront-js-2.0"
  publish = true

  code = replace(file("${path.module}/functions/viewer-request.js"), "__CONFIG__", jsonencode({
    primaryHost   = var.hostname
    redirectHosts = var.redirect_hostnames
  }))
}

resource "aws_cloudfront_function" "viewer_response" {
  name    = "${var.name}-viewer-response"
  runtime = "cloudfront-js-2.0"
  publish = true

  code = replace(file("${path.module}/functions/viewer-response.js"), "__CONFIG__", jsonencode({
    headers = local.security_headers
  }))
}

# The Free plan allows AWS managed cache policies only.
data "aws_cloudfront_cache_policy" "optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_cache_policy" "disabled" {
  name = "Managed-CachingDisabled"
}

resource "aws_cloudfront_distribution" "site" {
  comment             = var.name
  enabled             = true
  is_ipv6_enabled     = true
  http_version        = "http2and3"
  default_root_object = "index.html"
  price_class         = "PriceClass_All"
  web_acl_id          = aws_wafv2_web_acl.site.arn
  aliases             = var.domain_ready ? local.hostnames : []

  origin {
    origin_id                = "s3"
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id       = "s3"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    cache_policy_id        = data.aws_cloudfront_cache_policy.optimized.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.viewer_request.arn
    }

    function_association {
      event_type   = "viewer-response"
      function_arn = aws_cloudfront_function.viewer_response.arn
    }
  }

  dynamic "ordered_cache_behavior" {
    for_each = local.uncached_paths

    content {
      path_pattern           = ordered_cache_behavior.value
      target_origin_id       = "s3"
      viewer_protocol_policy = "redirect-to-https"
      allowed_methods        = ["GET", "HEAD"]
      cached_methods         = ["GET", "HEAD"]
      compress               = true
      cache_policy_id        = data.aws_cloudfront_cache_policy.disabled.id

      function_association {
        event_type   = "viewer-response"
        function_arn = aws_cloudfront_function.viewer_response.arn
      }
    }
  }

  # S3 answers 403, not 404, for a missing file when listing is not allowed.
  custom_error_response {
    error_code            = 403
    response_code         = 404
    response_page_path    = "/404.html"
    error_caching_min_ttl = 10
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = !var.domain_ready
    acm_certificate_arn            = var.domain_ready ? var.certificate_arn : null
    ssl_support_method             = var.domain_ready ? "sni-only" : null
    minimum_protocol_version       = var.domain_ready ? "TLSv1.2_2021" : null
  }
}

resource "aws_pricingplanmanager_subscription" "free" {
  plan_family = "CloudFront"
  plan_tier   = "FREE"

  resource_arns = [
    aws_cloudfront_distribution.site.arn,
    aws_wafv2_web_acl.site.arn,
  ]
}

resource "aws_route53_record" "site" {
  for_each = var.domain_ready ? {
    for pair in setproduct(local.hostnames, ["A", "AAAA"]) : "${pair[0]} ${pair[1]}" => {
      name = pair[0]
      type = pair[1]
    }
  } : {}

  zone_id = var.zone_id
  name    = each.value.name
  type    = each.value.type

  alias {
    name                   = aws_cloudfront_distribution.site.domain_name
    zone_id                = aws_cloudfront_distribution.site.hosted_zone_id
    evaluate_target_health = false
  }
}
