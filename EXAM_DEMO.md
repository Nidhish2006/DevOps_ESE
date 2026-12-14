# CampusStack examination walkthrough

Dev and the shared bootstrap were deployed, rehearsed and torn down in Mumbai. Use the [archived AWS evidence](docs/evidence/README.md) for the submission. The [local preview](README.md#phase-3-website-and-local-preview) remains available for demonstrating the website with a disposable local MySQL database.

## Presentation order

| Step | Presenter | Show |
|---:|---|---|
| 1 | [Member 1](docs/viva/member-1-infrastructure.md) | Explain the architecture, the two Terraform roots, IAM, Dev/Test/Prod inputs and the 48-resource Dev apply. |
| 2 | Members 1 and 3 | Explain the first terminal's state lock, the second terminal's failed plan and the successful repeat plan after lock release. |
| 3 | [Member 2](docs/viva/member-2-application.md) | Show the AWS Dev screenshot. Use the local preview to add, reload and delete a synthetic student if asked for a live browser walkthrough. |
| 4 | [Member 3](docs/viva/member-3-delivery-observability.md) | Show GitHub CI and the Checkov reports, the release and rollback workflow, and the CloudWatch dashboard and alarms defined in Terraform. |
| 5 | Member 1 | Present the Mumbai cost estimate and the read-only cleanup verification. |

## Rehearsed architecture

```mermaid
flowchart LR
    A[VS Code Terraform CLI] --> R[Assumed IAM role]
    R --> S[S3 state by workspace]
    R --> D[DynamoDB state locking]
    B[Browser on this PC] --> T[Session Manager tunnel]
    T --> L[Internal ALB in two private subnets]
    L --> E[Private EC2 app in Auto Scaling group]
    E --> M[Private RDS MySQL with TLS]
    E --> C[CloudWatch application logs]
    L --> Q[CloudWatch metrics and alarms]
    Q --> N[SNS topic]
```

The network, compute and database modules share one workload configuration. Dev was deployed. Test and Prod used separate inputs and mocked plans. The browser reached the internal ALB through Session Manager. The ALB used HTTPS to reach the app, and the app used verified TLS to reach MySQL.

## Terraform evidence

1. Show the [live Dev apply](docs/evidence/dev-apply.txt), which added 48 resources.
2. Show the [competing plan](docs/evidence/dev-lock-conflict.txt) with the DynamoDB conditional-lock failure and an apply holding the workspace lock.
3. Show the [repeat plan](docs/evidence/dev-post-apply-plan.txt), which acquired the lock and returned **No changes**.
4. Show the [verified teardown](docs/evidence/aws-cleanup-verification.txt). Dev was destroyed first. The versioned buckets were then emptied and the shared bootstrap and operator role were removed.

The two-terminal rehearsal used Terraform apply in one terminal and Terraform plan with a zero lock timeout in the other terminal, both pointed at the same Dev key. A dashboard widget title provided a one-resource in-place update for the interactive rehearsal.

## Website and delivery

Show the [Dev website screenshot](docs/evidence/dev-website.png) with its Git commit and connected database. During the AWS rehearsal, a synthetic record survived a browser reload and was deleted after capture. The health endpoint checks the app process and the readiness endpoint checks MySQL.

Show the [GitHub Actions runs](https://github.com/Nidhish2006/DevOps_ESE/actions) and the [monitoring configuration](infra/monitoring.tf). The manual live release used the versioned S3 artifact. The repository's release workflow describes OIDC deployment and rollback. Use the [AWS cost estimate](docs/aws-cost-estimate.md) to explain the time and usage assumptions.

<-----------END SEM----------->