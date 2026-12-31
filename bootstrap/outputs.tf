output "state_bucket" {
  description = "Set as the GitHub Actions secret TF_STATE_BUCKET."
  value       = aws_s3_bucket.state.id
}

output "plan_role_arn" {
  description = "Set as the GitHub Actions secret AWS_PLAN_ROLE_ARN."
  value       = aws_iam_role.plan.arn
}

output "apply_role_arn" {
  description = "Set as a secret named AWS_APPLY_ROLE_ARN in the aws-infra environment."
  value       = aws_iam_role.apply.arn
}
