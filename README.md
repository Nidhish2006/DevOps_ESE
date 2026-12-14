# CampusStack

University DevOps examination project for UC02. The first runnable component is the Terraform bootstrap for shared state. [Project context](PROJECT_CONTEXT.md) maps each implementation phase to the marks and evidence required.

The AWS rehearsal and teardown are complete. Use the [exam walkthrough](EXAM_DEMO.md), [rehearsal evidence](docs/evidence/README.md) and [Mumbai cost estimate](docs/aws-cost-estimate.md) to review the deployment. The local preview below runs independently of AWS.

Viva preparation guides are available for [Member 1 · Infrastructure](docs/viva/member-1-infrastructure.md), [Member 2 · Application](docs/viva/member-2-application.md) and [Member 3 · Delivery and observability](docs/viva/member-3-delivery-observability.md).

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

## Phase 2 workload

### Infrastructure-only rehearsal

Set `infrastructure_demo=true` for a topology and state demonstration. With an initialized remote backend, an assumed operator role authorized for workload planning, and the existing `dev` workspace selected, set `TF_VAR_account_id` to the expected account and run from the repository root:

```powershell
terraform -chdir=infra plan '-var-file=env/dev.tfvars' '-var=infrastructure_demo=true'
```

This mode puts an internal HTTP ALB in the private app subnets. The listener accepts traffic from the VPC CIDR. The launch template and Auto Scaling group are visible, with minimum, desired and maximum capacity all set to zero. An ACM certificate, examiner CIDR and application release are optional in this mode. The CloudWatch dashboard, alarms and SNS topic are still defined. Notifications for an empty fleet are disabled. NAT gateway, ALB and RDS costs still apply if the plan is deployed. Use the full application mode for browser, rollout, rollback and app recovery demonstrations.

### Private Dev website rehearsal

Set both `infrastructure_demo=true` and `rehearsal_website=true` to run one EC2 instance in Dev. The internal ALB accepts HTTP only from the app security group. Its target connection uses HTTPS, and MySQL requires TLS. The instance joins AWS Systems Manager through its role and uses the existing release bucket and SHA inputs. Publish the exact release before applying the workload plan. An ACM certificate and examiner CIDR are optional for this mode.

After the approved apply and successful instance registration, run this from `infra/` in PowerShell with the authorized operator profile and the AWS Session Manager plugin installed:

```powershell
$alb = terraform output -raw alb_dns_name
$node = aws autoscaling describe-auto-scaling-groups --region ap-south-1 --auto-scaling-group-names campusstack-dev --query "AutoScalingGroups[0].Instances[?LifecycleState=='InService'].InstanceId | [0]" --output text
aws ssm start-session --region ap-south-1 --target $node --document-name AWS-StartPortForwardingSessionToRemoteHost --parameters "host=$alb,portNumber=80,localPortNumber=5082"
```

Leave the tunnel terminal open and show [CampusStack on the rehearsal computer](http://localhost:5082/). Check `/ready`, then add, refresh and delete a synthetic student. The browser reaches the internal ALB through the managed EC2 instance. Close the tunnel when the demo ends. [AWS Session Manager port forwarding](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-sessions-start.html)

Run these local checks from the project root in PowerShell. The test process uses dummy identities and inputs. The workspace selection is scoped to the script block and restored on exit.

```powershell
terraform -chdir=infra init -backend=false -input=false -lockfile=readonly
terraform -chdir=infra validate
& {
    $priorWorkspace = $env:TF_WORKSPACE
    try {
        foreach ($stage in 'dev', 'test', 'prod') {
            $env:TF_WORKSPACE = $stage
            terraform -chdir=infra test "-var-file=env/$stage.tfvars"
            if ($LASTEXITCODE -ne 0) { throw "Test failed for $stage" }
        }
    } finally {
        $env:TF_WORKSPACE = $priorWorkspace
    }
}
```

The workload root is `infra/`. The S3 backend in `versions.tf` puts each named workspace at `environments/<workspace>/workload/terraform.tfstate`. When the backend exists, its bootstrap outputs supply the three values illustrated in `backend.tfbackend.example`. The current validation workflow skips that backend.

| File | What to explain in the viva |
|---|---|
| `infra/main.tf`, `variables.tf`, `env/*.tfvars` | The root wires the same three modules for each environment. The environment input must match the active workspace. The provider checks the intended account, and STS identity must be an assumed role. Each environment gets a different /16 CIDR. |
| `modules/network/` | Each of two standard AZs contains public, app and DB subnets. Public routes use an internet gateway, private app routes use one shared NAT, and DB routes stay local. The single NAT lowers hourly cost and creates an AZ dependency. |
| `security.tf` | Examiner CIDR → ALB on 443, ALB SG → app SG on 8443, app SG → DB SG on 3306. App instances can initiate HTTPS to retrieve software, artifacts and secrets. |
| `modules/database/` | Private, encrypted Single-AZ RDS MySQL 8.4, two-AZ subnet group, mandatory TLS, one-day backups and an RDS-managed master secret. Final snapshots are disabled for disposable exam data. |
| `modules/compute/` | HTTPS listener, HTTPS target group, Amazon Linux 2023 launch template, encrypted EBS, IMDSv2, instance role and ELB-health-aware ASG. One instance serves normally, two can overlap during a rolling refresh. |
| `modules/compute/startup.sh.tftpl` | Writes runtime metadata to `/etc/campusstack/runtime.json`, fetches the selected release and executes its installer. The instance reads the DB secret at runtime. Secret values stay out of user data and tfvars. |
| `outputs.tf` and `tests/workload.tftest.hcl` | The outputs identify the ALB, ASG and target group for later integration. The tests exercise Terraform plans using a mocked AWS provider. |

**Integration contract.** Phase 3 must deliver a tarball with `install.sh` at its root, a service listening on HTTPS 8443, and `GET /health` returning 200 without a database query. The release needs to configure its target-side TLS certificate and verify the RDS server certificate. The ALB encrypts its target connection and relies on the security groups to restrict peers. The release pipeline must publish an immutable `releases/<full-commit-sha>/app.tar.gz` in the private release bucket and restrict write access because the installer runs as root. The current runtime role reads release objects and the environment's RDS-managed secret. That secret carries master privileges; include a limited application DB user and separate credential in the application integration before using real student data.

**Live prerequisites.** Use an assumed-role profile, actual account ID, approved examiner CIDR, an issued regional ACM certificate and matching DNS record, an existing artifact bucket and a published release SHA. Confirm engine/class availability in the chosen region and the cost estimate before approval. Phase 2 validates the infrastructure definition locally. The application, release pipeline and live health evidence arrive in subsequent phases.

## Phase 3 website and local preview

From the repository root in Windows PowerShell, start the site in a terminal and open [CampusStack on this computer](http://127.0.0.1:5080/).

```powershell
python -m venv .venv
.\.venv\Scripts\python -m pip install -r tests/requirements.txt
$env:MYSQLD = 'C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqld.exe'
.\.venv\Scripts\python -m pytest -q
.\.venv\Scripts\python tools/local_preview.py
```

Use your own MySQL executable path if it differs. The preview and integration tests each initialize a separate temporary MySQL data directory, generate a local TLS certificate and credentials, and listen on loopback. Press Ctrl+C in the preview terminal to stop it and discard its demo records. Use synthetic student data. In CI, supply MYSQLD or put mysqld on PATH to run the integration check.

| File or endpoint | Purpose |
|---|---|
| `app/campusstack.py` | Flask serves the static frontend and JSON API, and executes parameterized MySQL queries. Each worker creates the students table if needed on its first DB request. The unique roll number prevents duplicate registrations. |
| `app/static/index.html`, `register.css`, `register.js` | Browser interface for adding, viewing and deleting students and checking environment, release and connection status. |
| `GET /health`, `GET /ready` | Liveness works independently of the database. Readiness verifies the students table is accessible and returns 503 during a DB outage. |
| `app/install.sh`, `app/campusstack.service` | The Amazon Linux 2023 installer creates a Python 3.12 virtual environment, installs dependencies, downloads the RDS CA bundle and prepares a target TLS certificate. systemd starts Gunicorn on HTTPS 8443 under a dedicated user. |
| `tools/local_preview.py`, `tests/` | Launch a self-contained browser preview and exercise routes, outages and the real MySQL lifecycle. Local tests supply credentials in memory. In AWS the instance role reads the configured Secrets Manager secret at runtime. |

The browser loads HTML, CSS and JavaScript from the same origin as the API. JavaScript calls `GET /api/students` to list the roster, `POST /api/students` with JSON fields `roll_number` and `name` to add a record, and `DELETE /api/students/<id>` to remove it. The API returns 201 for creation, 204 for deletion and 409 for a duplicate roll number. A failed roster request leaves the page available with a Refresh button. Use `tools/local_preview.py --port 5081` to run alongside a previous preview on port 5080.

The release workflow packages the tracked `app/` tree using `git archive --format=tar.gz --output=app.tar.gz HEAD app`. A commit archive gives the files a stable timestamp. EC2 startup removes the leading `app/` directory while extracting. The database connector verifies the RDS certificate chain and endpoint hostname. [Amazon RDS certificate bundles](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/UsingWithRDS.SSL.html)

## Phase 4 delivery and monitoring

| Component | Purpose |
|---|---|
| `.github/workflows/ci.yml` | Runs on pull requests and pushes to main. Formats and validates both Terraform roots, plans the three workspaces with a mock provider, tests the app, packages the commit, and uploads Checkov JUnit reports for both roots. Set MYSQLD or put mysqld on PATH to include the disposable MySQL test. |
| `bootstrap/delivery.tf` | Creates a private, versioned release bucket with conditional writes and one GitHub OIDC role per environment. Set the owner/repository through `github_repository`. If the AWS account already has a GitHub OIDC provider, supply its ARN via `existing_github_oidc_provider_arn`. |
| `.github/workflows/release.yml` | Dispatches publish, deploy or rollback against a protected GitHub environment. The job exchanges its GitHub OIDC token for a short-lived AWS session and serializes releases per stage. |
| `tools/release.sh`, `tools/check_release_plan.py` | Publish a SHA-addressed artifact, check the saved Terraform plan and permit only in-place launch template and Auto Scaling group changes. Wait for a rolling refresh and an ALB target using the expected launch template version. |
| `infra/monitoring.tf` | Creates a dashboard for healthy targets, 5xx responses and p95 latency, plus alarms, an SNS topic and an optional email subscription. The EC2 startup script configures the CloudWatch agent to collect Gunicorn logs into a seven-day log group. |

### Setup after deployment authorization

1. In GitHub, create environments named `dev`, `test` and `prod`. Restrict deployments to `main`, set required reviewers where supported, and protect `main` with CI and review. The OIDC trust matches exact repository and environment claims, so use GitHub environment branch rules to enforce the allowed branch. [GitHub OIDC for AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws)
2. Apply the bootstrap using the approved operator role and configure each GitHub environment with `AWS_REGION`, `AWS_ACCOUNT_ID`, `DELIVERY_ROLE_ARN`, `STATE_BUCKET`, `LOCK_TABLE`, `ARTIFACT_BUCKET`, `CERTIFICATE_ARN`, and `EXAMINER_CIDR`. Set `ALERT_EMAIL` as an environment secret if email alarms are required. Supply the same value privately when the operator provisions the workload. The subscription is created through Terraform and must be confirmed by its recipient.
3. Dispatch **publish** from main to store the first artifact. It prints the commit in the GitHub run and stores `releases/<commit-sha>/app.tar.gz`. Provision the selected workspace with the operator role using that SHA and the same GitHub environment inputs. Complete any infrastructure changes with the operator before running a release.
4. After an app change merges, dispatch **deploy** from main. The workflow uses the selected commit, saves and checks a locked plan, then applies it to the existing workspace. Verify the displayed SHA and `/ready` through the allowed ALB client. The runner checks target health through AWS APIs so ingress can stay restricted.
5. To roll back, dispatch **rollback** with a full known-good SHA already published to S3. This runs the same update and health checks using the previous artifact. Verify the UI version, DB readiness and retained synthetic student record. If a prior refresh is still active, let it finish or have the approved operator cancel it before retrying.

Capture the Actions runs for release and rollback, the dashboard, application logs and an SNS alarm or recovery email. Keep the Checkov reports. The scan reports findings without failing the workflow. Review the existing demo trade-offs, including Single-AZ RDS, seven-day log retention, optional higher-cost protections and disabled deletion protection. During final cleanup, clear both versioned state and release bucket objects after workload teardown.

## Team branches

Use local main as the integration branch. Each member creates a focused branch using `git switch -c feature/<topic>`, stages named files with `git add <files>`, and inspects `git diff --cached` before committing. Use the actual contributor's identity for their work. When GitHub is connected, review and merge through pull requests. Keep scope, verification results and pending work current in the project context.
