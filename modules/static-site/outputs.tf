output "bucket" {
  value = aws_s3_bucket.site.id
}

output "distribution_id" {
  value = aws_cloudfront_distribution.site.id
}

output "cloudfront_domain" {
  value = aws_cloudfront_distribution.site.domain_name
}

output "deploy_role_arn" {
  value = aws_iam_role.deploy.arn
}

output "plan_status" {
  description = "Status of the CloudFront flat-rate plan; ACTIVE when covered."
  value       = aws_pricingplanmanager_subscription.free.status
}
