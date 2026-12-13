# Member 3 · Delivery, security checks and observability

**Own terminal B during the lock demonstration and the monitoring close.** Show what ran live and explain how the GitHub workflow is designed to deliver and roll back a release.

## What this workstream delivered

| Area | What to explain | Where to show it |
|---|---|---|
| CI and Checkov | CI formats and validates both Terraform roots, runs mocked workspace plans and application tests, packages the app, and uploads Checkov reports. The current Checkov scan reports findings for review. | [CI workflow](../../.github/workflows/ci.yml) |
| OIDC, deployment and rollback | Each GitHub environment has a role that trusts its exact repository/environment claim. The release workflow requests short-lived AWS credentials. It selects a SHA-addressed S3 artifact, checks that the plan only updates the existing app fleet, and checks rollout health. Rollback selects a previously published SHA through the same path. | [OIDC and release roles](../../bootstrap/delivery.tf) · [Release workflow](../../.github/workflows/release.yml) · [Release script](../../tools/release.sh) |
| Visibility | The dashboard shows healthy targets, application 5xx responses and p95 target latency. EC2 sends Gunicorn logs to CloudWatch. The healthy-target and 5xx alarms target an SNS topic. | [Monitoring Terraform](../../infra/monitoring.tf) · [Live CloudWatch dashboard](https://ap-south-1.console.aws.amazon.com/cloudwatch/home?region=ap-south-1#dashboards:name=campusstack-dev) |

**Live evidence:** the release archive was published under the displayed Git SHA and its checksum was verified. The site returned a connected database status, the ALB target became healthy and CloudWatch received application logs. The GitHub environments and OIDC roles are configured. The rehearsal has no GitHub Actions deployment or rollback run and no SNS email delivery evidence.

## What to show live

1. With Member 1 waiting at the apply confirmation prompt, run terminal B from the [two-terminal walkthrough](../../EXAM_DEMO.md#2-demonstrate-plan-lock-contention-and-live-apply). Point out `OperationTypeApply`. After Member 1 applies, repeat the plan to show the released lock.
2. In the AWS Console, select **Mumbai** and open CloudWatch → **Dashboards** → **campusstack-dev**. Refresh to show the updated health widget label after the Terraform apply. Show the three widgets and the healthy count.
3. In CloudWatch → **Logs → Log groups**, open `/campusstack/dev/app` and show a recent request. Open the **campusstack-dev** alarms and show the configured SNS action. An empty 5xx chart can be normal for the selected time range. Generate a few normal requests on the website if the latency chart is sparse.
4. Show the GitHub workflow YAML and release commit. Explain how a prior SHA would be rolled back through the same rolling mechanism. Use the live release and browser evidence for the path that was exercised.

## Viva questions

- **Why OIDC?** GitHub can exchange a short-lived identity token for an AWS role session. The trust policy checks the audience and the exact repository and environment subject.
- **What does Checkov do?** It scans the Terraform definitions for policy findings. This project publishes those findings in report-only mode.
- **How does rollback preserve records?** It changes the app release on the fleet. The existing RDS instance and its student table stay in place.
- **What does each metric tell you?** Healthy targets show routing availability, target 5xx counts show application errors and p95 latency describes the slow end of served requests.

**Evidence to review before the exam:** Git commits `57b46fe`, `f48dde5` and `76b6d4f). These identify project changes. Use your actual edits, reviews, tests and demo contributions when answering individual-credit questions.
