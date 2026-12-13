# Member 1 · Terraform, networking and state

**Own the opening and the two-terminal Terraform demonstration.** Explain the UC02 problem of concurrent infrastructure changes, then show how CampusStack keeps Dev state remote and locked.

## What this workstream delivered

| Area | What to explain | Where to show it |
|---|---|---|
| Bootstrap | A separate Terraform root creates the S3 state bucket and DynamoDB lock table. Bucket versioning, SSE-S3, public access blocking and TLS protect the state. The lock table uses the string partition key `LockID`. | [Bootstrap Terraform](../../bootstrap/main.tf) |
| Identity and workspaces | The CLI assumes `CampusStackOperator`. Dev, Test and Prod use matching workspace and tfvars names. The root rejects a mismatch before planning the workload. Dev is deployed. Test and Prod are defined and were checked locally using the mock provider. | [S3 backend](../../infra/versions.tf) · [Variables](../../infra/variables.tf) · [Environment files](../../infra/env/) |
| Network and module wiring | The VPC spans two Availability Zones with public, private app and private database subnets. One NAT gateway provides app egress. The database tier has local routing. Root wiring passes subnet and security group IDs to the child modules. | [Root wiring](../../infra/main.tf) · [Network module](../../infra/modules/network/main.tf) · [Security groups](../../infra/security.tf) |

Show the bootstrap and workload as separate state boundaries. Point out the live Dev key `environments/dev/workload/terraform.tfstate` and the corresponding IAM and lock scope. Show how terminal B fails while A waits for approval, then succeeds after A applies the dashboard update. The initial apply created 48 resources. The exam apply updates one existing dashboard.

## What to show live

1. Open the module diagram, both Terraform roots and the Dev tfvars.
2. Show the assumed-role ARN and `terraform workspace show` in terminal A. Use the [two-terminal commands](../../EXAM_DEMO.md#2-demonstrate-plan-lock-contention-and-live-apply).
3. Confirm **0 to add, 1 to change, 0 to destroy**. Leave terminal A at the confirmation prompt and cue Member 3 to run the competing plan. Type `yes` after the lock error is visible.
4. Show the successful apply and the follow-up plan returning **No changes**. Hand off to Member 2 for the browser demo.

## Viva questions

- **Why bootstrap separately?** The S3 bucket and lock table must exist before the workload can initialize its remote backend.
- **Why have both S3 versioning and DynamoDB locking?** Versioning gives a recovery history. Locking coordinates concurrent Terraform operations for a state key.
- **Do workspaces give separate AWS accounts?** The workspaces use different state keys. IAM policies scope state access, and the deployment can still use one AWS account.
- **Why one NAT gateway?** It provides private app egress with one gateway charge. The trade-off is an Availability Zone dependency.
- **Why keep DynamoDB locking?** The UC02 rehearsal uses it to demonstrate lock contention. This project pins the Terraform version, and the backend reports that the DynamoDB option is deprecated.

**Evidence to review before the exam:** Git commits `742787e`, `fd56bd0` and `76b6d4f`. These identify project changes. Use your actual edits, reviews, tests and demo contributions when answering individual-credit questions.
