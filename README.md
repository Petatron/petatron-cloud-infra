# petatron-cloud-infra

Terraform for Petatron's AWS infrastructure.

## First-time setup

Run once, by a person, after the AWS account exists. It needs an admin CLI profile named `petatron`.

1. Create the state bucket, CI roles, budget and audit trail, with state kept locally for now:

   ```bash
   cd bootstrap
   export AWS_PROFILE=petatron
   terraform init
   terraform apply -var alert_email=<address>
   ```

2. Move that local state into the new bucket:

   ```bash
   BUCKET="$(terraform output -raw state_bucket)"
   cp backend.tf.example backend.tf
   terraform init -migrate-state -backend-config="bucket=$BUCKET"
   ```

   `backend.tf` holds no account details, so commit it. Then delete the local `terraform.tfstate*` files.

3. Store the outputs as GitHub Actions secrets, so CI logs mask the account ID:

   ```bash
   gh secret set TF_STATE_BUCKET --body "$(terraform output -raw state_bucket)"
   gh secret set AWS_PLAN_ROLE_ARN --body "$(terraform output -raw plan_role_arn)"
   gh secret set AWS_APPLY_ROLE_ARN --env aws-infra --body "$(terraform output -raw apply_role_arn)"
   ```

4. Turn on the deploy workflow:

   ```bash
   gh variable set AWS_READY --body true
   ```

## Making a change

A pull request shows the plan. Merging to `main` starts the apply, which waits for approval in the
`aws-infra` environment.

## Checks

`./scripts/validate.sh` checks formatting and validates every root module without AWS access.
