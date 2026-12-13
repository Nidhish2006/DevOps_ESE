# CampusStack

University DevOps examination project for UC02. The first runnable component is the Terraform bootstrap for shared state. [Project context](PROJECT_CONTEXT.md) maps each implementation phase to the marks and evidence required.

## Phase 1 on Windows

Run these from the repository root. They need Terraform 1.14.7 and internet access to install the locked AWS provider. They can run without AWS credentials.

```powershell
terraform fmt -check -recursive
terraform -chdir=bootstrap init -backend=false -input=false
terraform -chdir=bootstrap validate
git status --short --branch
```

Formatting checks the HCL layout. Initialization installs provider dependencies and skips backend configuration. Validation checks the configuration against the provider schema. Git status shows the active branch and files available for review. The provider lock file records the selected version and checksums and belongs in Git.

## Bootstrap design and file map

| File | Responsibility |
|---|---|
| `bootstrap/versions.tf` | Pins Terraform and constrains the AWS provider. The separate local backend breaks the dependency on the S3 bucket that must first be created. |
| `bootstrap/variables.tf` | Requires a team-selected region, expected account ID and owner tag. Supply them through a private local tfvars file when planning is authorized. |
| `bootstrap/main.tf` | Checks role identity, applies common tags, creates the state bucket and configures versioning, SSE-S3 encryption, public access blocking and a TLS-only bucket policy. The on-demand DynamoDB table uses a string partition key named LockID. |
| `bootstrap/outputs.tf` | Supplies bucket, region and table names to configure the workload backend after an approved deployment. |
| `.gitignore` | Excludes state, cached providers, common plan filenames, local inputs and credentials. Only reviewed workload environment files are allowlisted. Use the .tfplan extension for saved plans. |

**Before any live initialization**, choose a protected bootstrap state path outside this OneDrive-synced repository. Configure the local backend using `-backend-config="path=<absolute-private-path>/bootstrap.tfstate"` with an existing private parent directory. Keep the bootstrap operator's backup there as well. That state tracks the backend itself until final cleanup. The bucket has force deletion disabled. After all workloads are destroyed, review and explicitly approve deletion of old object versions and delete markers before removing the backend.

## Identity and module handoff

- **Bootstrap operator (Member 1).** Use an existing temporary assumed-role profile with permission to manage the project state bucket, bucket settings and lock table. Configure the profile locally. Both the expected account check and the STS role identity check run when planning against AWS. Account, role, region and permissions still need verification.
- **Workload operator (Member 1).** Use a temporary role profile for both the S3 backend and AWS provider. Backend access needs bucket listing, scoped object access at the workspace paths, and DynamoDB DescribeTable, GetItem, PutItem and DeleteItem on the lock table. Scope workload provisioning permissions separately. Keep the bootstrap state private to its operator.
- **GitHub Actions (Member 3).** Plan a separate OIDC trust restricted by audience and repository/ref or protected environment. Separate planning permissions from approved deployment privileges. The EC2 instance role (Member 2) needs access only to its release, DB secret and logging destinations.
- **Network → compute/database (Member 1).** Export VPC ID, two public subnet IDs, two private app subnet IDs and two private DB subnet IDs. Root owns the ALB, app and DB security groups and their tier-to-tier rules. Pass their IDs to child modules to avoid cyclic dependencies.
- **Database → compute (Member 2).** Pass DB endpoint, port and managed secret ARN. EC2 retrieves credentials at runtime with its role. Compute accepts artifact bucket/key and version and exports ALB and ASG identifiers for monitoring.
- **Per-environment root (Member 1).** Use the same module calls and matching dev/test/prod inputs. Set the backend workspace prefix explicitly in Phase 2 and scope IAM paths to match. The root will reject mismatched workspace and environment values.

## Git workflow

Use local main as the integration branch. Each member creates a focused branch using `git switch -c feature/<topic>`, stages named files with `git add <files>`, and inspects `git diff --cached` before committing. Use the actual contributor's identity for their work. When GitHub is connected, review and merge through pull requests. Keep scope, verification results and pending work current in the project context.
