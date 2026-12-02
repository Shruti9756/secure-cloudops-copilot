# GitHub Actions AWS identity foundation

This foundation is managed separately by
`infra/terraform/environments/github-delivery`.

Its state key is `states/shared/github-delivery.tfstate` in the existing
private Terraform state bucket. It is not controlled by staging's
`runtime_enabled` switch.

## Initial scope

The initial identity checkpoint defines:

- The account-wide GitHub OIDC identity provider.
- The `secure-cloudops-github-oidc-smoke` login-test role.

The role has no attached permissions policy. Its trust requires audience
`sts.amazonaws.com` and this exact repository/branch subject:

`repo:Shruti9756@103516233/secure-cloudops-copilot@1323171008:ref:refs/heads/codex/v04-aws-platform`

The repository's immutable subject format was checked before defining trust.
Do not replace it with the older name-only format or a wildcard.

## Safety boundaries

Do not attach deployment, secret-reading, Terraform-state, or image-pushing
permissions to this smoke-test role.

The `AWS OIDC identity smoke test` job in `.github/workflows/ci.yml` runs
only for a manual `workflow_dispatch` on `codex/v04-aws-platform`.

It requests 15-minute credentials and verifies the exact AWS account,
assumed role, and run-specific session using `aws sts get-caller-identity`.
It does not build, push, deploy, read secrets, or change AWS resources.

Push and pull-request runs skip this AWS job. The other CI quality jobs
still run normally.

The workflow definition alone is not proof of successful authentication.
Record a successful manual run and its PASS message as test evidence.

Do not add long-lived AWS access keys to GitHub secrets.
Do not add OIDC token permissions to ordinary pull-request CI jobs.

Review this root's plan and IAM provisioning permissions before applying.
Do not apply the staging platform root to provision these identity resources.
Do not use `terraform destroy` on this shared identity foundation.

## Verified identity and image-security checkpoints

The manual [CI run 38776286863](https://github.com/Shruti9756/secure-cloudops-copilot/actions/runs/38776286863)
completed successfully on commit `0e4bf19eaefe93b015c80e8b7e8f532ee4eb2bd5`.
All six jobs passed, including the identity-only AWS OIDC smoke test and
the API image build and vulnerability scan. Image validation details are
recorded in [API image-security evidence](api-image-security.md).

That earlier run verified authentication and build/scan checks, not image
publication or application deployment. The later publishing checkpoint is
recorded below.

## API image-publisher IAM foundation — applied

The separate publisher role and its inline policy were applied on
15 October 2026: **2 added, 0 changed, 0 destroyed**. The role ARN is:

`arn:aws:iam::291667884598:role/secure-cloudops-github-api-image-publisher`

A follow-up `github-delivery` plan with `-detailed-exitcode` reported no
changes. The existing OIDC provider and identity-only smoke role were not
modified by this apply.

The publisher uses the same exact audience and immutable repository/branch
subject restrictions, with its own trust policy. Its permissions are limited
to publishing and inspecting images in `secure-cloudops-staging/api`, account
`291667884598`, region `us-east-1`.

The publisher policy grants no ECS deployment, IAM administration,
Secrets Manager, or Terraform-state access. ECR registry authentication
uses `ecr:GetAuthorizationToken` on `*`, restricted to `us-east-1`;
repository operations use the exact API repository ARN. A token permission
is not permission to push to every repository.

GitHub assumption of this publisher role and actual API image publication
were verified on 16 October 2026 (Asia/Kolkata) by manual
[CI run 38788426230](https://github.com/Shruti9756/secure-cloudops-copilot/actions/runs/38788426230),
commit `998e4bfb58dd9c3f6463d4de7ae61b4db8a25235`. All seven jobs passed.
The separate [publisher job](https://github.com/Shruti9756/secure-cloudops-copilot/actions/runs/38788426230/job/116607014135)
successfully checked the transferred image archive, obtained publisher-role
credentials, verified the exact AWS account/role session, pushed the image,
and compared its push digest with ECR. The earlier identity-only smoke
job remains a separate check, not the evidence for publisher permissions.

The read-only ECR lookup confirmed the matching commit tag and manifest
digest `sha256:137956eac847118421725ce246b46bcb5466c90a899e3eb4682a15ac78923d20`.
The complete image reference, push timestamp, and remaining validation
boundaries are recorded in
[API publication evidence](api-image-security.md#api-image-publication--verified-16-october-2026).

The `publish_api_image` manual input defaults to `false`. Its publishing
job has OIDC permission; the build/scan job does not. Publication uses the
exact scanned archive rather than a rebuild. No ECS deployment, database
migration, service start, or runtime-on apply is performed by this path.

## Staging Terraform plan-only role — applied; CI run pending

The `github-delivery` Terraform root now defines a separate
`secure-cloudops-github-staging-terraform-plan` role. Its trust is pinned to
the same exact repository and branch subject as the smoke and publisher roles.
The manual `plan_staging_terraform` workflow input defaults to `false` and is
available only on `codex/v04-aws-platform` in this repository.

This job plans the staging platform root with runtime, queue, and document
storage disabled. It uses the real remote staging state and the backend's S3
lock, but passes `-refresh=false`. That option is deliberate: Terraform state
contains sensitive infrastructure data, and the staging state also manages
write-only Secrets Manager versions. The plan role can read the exact staging
state object, list only its key prefix, and create/read/delete only its `.tflock`
object; it cannot write the state object or call AWS service APIs to refresh
managed resources. It receives only `sts:GetCallerIdentity` for account
verification. The runtime-off plan does not request secret values.

Because refresh is disabled, this CI plan compares the checked-in
configuration with the latest remote Terraform state but **does not detect
drift in live AWS resources**. No binary plan is saved or uploaded, and the
job has no apply or AWS resource-mutation permission. Treat the remote state
as sensitive: this role can read the complete staging state, so keep the
workflow limited to the trusted manual branch and do not add it to PR jobs.

The reviewed `github-delivery` plan added exactly the role and its inline
policy: **2 added, 0 changed, 0 destroyed**. The live role trust and lock-file
write scope were checked after apply, and a follow-up `github-delivery` plan
reported no changes. The workflow has not yet been pushed or run, so successful
GitHub OIDC assumption and the remote-state plan remain to be verified.

Review the `github-delivery` plan before applying any new IAM resources.
Defining or creating a publisher role alone does not publish an image,
wire a workflow, start staging, or complete the delivery milestone.
