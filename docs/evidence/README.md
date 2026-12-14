# UC02 exam evidence

CampusStack Dev ran in AWS Mumbai and was torn down on 14 December 2026. The network, compute and database modules are in [infra](../../infra/). The evidence below uses sanitized text transcripts and a browser screenshot with synthetic data.

| Evidence | What it establishes |
|---|---|
| [Bootstrap initial apply](bootstrap-initial-apply.txt) and [continuation apply](bootstrap-continuation-apply.txt) | Terraform created the shared backend and GitHub delivery IAM. The first apply needed a scoped S3 read permission. The continuation completed the remaining approved additions. |
| [Live Dev apply](dev-apply.txt) | Terraform applied the 48-resource Dev workload to AWS and released its state lock. |
| [Live state-lock conflict](dev-lock-conflict.txt) | An independent plan failed with the DynamoDB conditional-lock error while the Dev apply held the lock. This is the original terminal transcript. |
| [Repeat plan](dev-post-apply-plan.txt) | A plan with the deployed release settings acquired the lock successfully and reported no changes. |
| [AWS-backed browser screenshot](dev-website.png) | The Dev website was serving the displayed release, the database reported connected, and the synthetic record appeared after a browser reload. |
| [AWS cleanup verification](aws-cleanup-verification.txt) | A read-only inventory after teardown confirmed the Dev services and shared bootstrap were absent. Local bootstrap state had zero managed resources. |
| [Mumbai cost estimate](../aws-cost-estimate.md) | Four-hour estimate based on published on-demand rates and stated usage assumptions. |

Dev is the environment demonstrated on AWS. Test and Prod used the same Terraform module graph and were validated with a mocked provider. The live application release was published directly to S3. The GitHub Actions release and rollback workflow and the SNS email path were configured for the project, with live execution of those paths outside the recorded rehearsal.
