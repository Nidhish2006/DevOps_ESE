# Member 3 · Delivery, security checks and observability

**Own the lock evidence and the monitoring close.** Show what ran during the AWS rehearsal and explain how the GitHub workflow is designed to deliver and roll back a release.

## What this workstream delivered

| Area | What to explain | Where to show it |
|---|---|---|
| CI and Checkov | CI formats and validates both Terraform roots, runs mocked workspace plans and application tests, packages the app, and uploads Checkov reports. The current Checkov scan reports findings for review. | [CI workflow](../../.github/workflows/ci.yml) |
| OIDC, deployment and rollback | Each GitHub environment has a role that trusts its exact repository/environment claim. The release workflow requests short-lived AWS credentials. It selects a SHA-addressed S3 artifact, checks that the plan only updates the existing app fleet, and checks rollout health. Rollback selects a previously published SHA through the same path. | [OIDC and release roles](../../bootstrap/delivery.tf) · [Release workflow](../../.github/workflows/release.yml) · [Release script](../../tools/release.sh) |
| Visibility | The deployed dashboard showed healthy targets, application 5xx responses and p95 target latency. EC2 sent Gunicorn logs to CloudWatch. The healthy-target and 5xx alarms targeted an SNS topic. | [Monitoring Terraform](../../infra/monitoring.tf) |

**Live evidence:** the release archive was published under the displayed Git SHA and its checksum was verified. The site returned a connected database status, the ALB target became healthy and CloudWatch received application logs. The GitHub environments and OIDC roles are configured. The rehearsal has no GitHub Actions deployment or rollback run and no SNS email delivery evidence.

## What to show after teardown

1. Open the [lock conflict](../evidence/dev-lock-conflict.txt) and [repeat plan](../evidence/dev-post-apply-plan.txt). Point out `OperationTypeApply` and explain the second terminal's failure.
2. Open the [monitoring Terraform](../../infra/monitoring.tf). Show the three dashboard widgets, two CloudWatch alarms, log group and SNS action. The CloudWatch dashboard and log group were removed during teardown.
3. Show [GitHub Actions](https://github.com/Nidhish2006/DevOps_ESE/actions) and the CI/Checkov results. Explain how a prior SHA would be rolled back using the release workflow.

## Viva questions

- **Why OIDC?** GitHub can exchange a short-lived identity token for an AWS role session. The trust policy checks the audience and the exact repository and environment subject.
- **What does Checkov do?** It scans the Terraform definitions for policy findings. This project publishes those findings in report-only mode.
- **How does rollback preserve records?** It changes the app release on the fleet. The existing RDS instance and its student table stay in place.
- **What does each metric tell you?** Healthy targets show routing availability, target 5xx counts show application errors and p95 latency describes the slow end of served requests.

**Evidence to review before the exam:** Git commits `57b46fe`, `f48dde5` and `76b6d4f). These identify project changes. Use your actual edits, reviews, tests and demo contributions when answering individual-credit questions.
