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

## Phase 2 workload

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

For the release stage, archive the **contents** of `app/` at the archive root. From a committed checkout, `git archive --format=tar.gz --output=app.tar.gz HEAD:app` builds the layout expected by the Phase 2 startup script. Store the resulting archive outside Git. Phase 4 will publish it under the commit SHA. The database connector verifies the RDS certificate chain and endpoint hostname. [Amazon RDS certificate bundles](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/UsingWithRDS.SSL.html)

## Team branches

Use local main as the integration branch. Each member creates a focused branch using `git switch -c feature/<topic>`, stages named files with `git add <files>`, and inspects `git diff --cached` before committing. Use the actual contributor's identity for their work. When GitHub is connected, review and merge through pull requests. Keep scope, verification results and pending work current in the project context.
