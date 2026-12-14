# CampusStack | UC02 examination plan

**Phase 4 implemented locally · Examination 14 December.** Workload Terraform, the student website, CI/CD configuration and monitoring have passed local checks. GitHub environment setup, cloud rehearsal and live evidence remain pending. Stop after each phase for team lead confirmation. Obtain separate explicit approval for apply, destroy and any chargeable operation, including workflow runs that perform them.

## Source and scope

Reviewed all three sheets of the Downloads copy of ESE_UseCases.xlsx. The project directory was empty. “Use Cases” A6:K6 defines UC02 (Unit 2, CO2, indicative effort 16 hours). “Evaluation Criteria” B5:K14 and B28:B34 define the shared 70-mark rubric and constraints. “Marks Sheet” G5:P5 confirms the allocation. Its UC03 entry is a worked example. Confirm UC02 allocation with the section if still pending.

The proposed architecture covers every named UC02 service (S3, DynamoDB, IAM, VPC, EC2 and RDS) and tool (Terraform, Git and AWS CLI). Completion requires working evidence. Use one root calling network, compute and database modules. Commit three nonsecret tfvars files and select the matching workspace. Guard against mismatches and use of default. Keep topology identical and vary environment identity and names. Workspaces separate state within a backend and share the account's IAM boundary.

Bootstrap an encrypted, versioned, public-access-blocked S3 bucket and DynamoDB table with string partition key LockID in a separate local-state root. Protect and retain its state outside Git until teardown. Use temporary role credentials for both backend and provider. Pin Terraform 1.14.7 locally and in CI and verify locking before the exam. DynamoDB locking is deprecated but expressly required here. [Terraform S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3)

**Core acceptance evidence:** module repository, environment tfvars, runnable README, role identity, three workspace-specific state paths, plans and approved create/destroy transcripts. Capture screenshots of two sessions on the same backend and workspace. During the approved rehearsal hold an interactive apply with a harmless pending change at its confirmation prompt. In a second checkout run `terraform plan -lock-timeout=0s -var-file=env/dev.tfvars` from the workload root. Capture the lock conflict, cancel the first operation normally and repeat the plan to show release. Rehearse before relying on it live. Never bypass locking or force-unlock an active holder.

## Rubric to evidence

| Criterion | Marks | What the examiner should see |
|---|---:|---|
| Architecture | 8 | Diagram showing two AZs, subnet boundaries, routes and traffic flows. Explain all six Well-Architected pillars, including the availability, cost and sustainability effects of running one demo stack. |
| AWS implementation | 12 | Browser → ALB → private EC2 → private RDS MySQL. Add, list and delete a synthetic student. Display environment, commit version and DB connectivity. Show backend services and role identity. |
| IaC and automation | 10 | Bootstrap, reusable modules, environment parity, independent state, lock conflict and repeatable plan/apply/destroy. Console-only work caps this criterion at Needs Improvement. |
| CI/CD | 10 | Commit triggers tests, packaging and eligible deployment during an explicitly approved deployment window. Store a versioned release by commit SHA in a private S3 artifact bucket separate from state. Pin the release in a launch-template version, roll the ASG and restore the previous release through the same process. Save pipeline history and app versions before/after. |
| Security | 8 | Restricted SG-to-SG ingress, scoped Terraform, CI and EC2 roles, repository/ref-scoped GitHub OIDC, RDS-managed credentials in Secrets Manager, Checkov report, encrypted storage, TLS evidence. Hard-coded AWS keys cap this criterion at 2. |
| Monitoring and reliability | 7 | App logs in CloudWatch, dashboard for target health, errors and latency, alarm to confirmed SNS subscriber. Stop the app on a disposable instance in an approved drill. Show unhealthy target, alarm, ASG replacement, healthy service and retained DB record. |
| Cost and hygiene | 3 | Dated regional AWS Pricing Calculator estimate with duration, quantities and assumptions. Tag Project, Environment and Owner. Verify deletion after evaluation. |
| Documentation and Git | 5 | README with setup, diagram, commands and expected results. Each member owns a feature branch, makes logical commits under their own identity and reviews an integration change. |
| Demo and viva | 7 | Each member runs their segment and explains a trade-off and a failure mode. Link commits, PRs and evidence to owners. Viva marks may be individual. |

## Design choices to settle before deployment

- Put the ALB in public subnets, app instances in private app subnets and RDS in private DB subnets across two AZs. Permit ALB-to-app on the app port and app-to-DB on 3306. Use one NAT gateway for app bootstrap and outbound package/service access during the short exam window. DB subnets need no internet default route. A single NAT creates an AZ dependency.
- Use one small app instance at steady state, allow temporary surge for rolling releases, and use Single-AZ RDS with a two-AZ subnet group for the demo. This demonstrates recovery with possible interruption. Multi-AZ RDS, dual NAT and multiple always-on app instances are availability upgrades. Confirm regional availability, pricing and account eligibility before choosing sizes.
- Prepare all three environments. Rehearse sequential provisioning, retain per-environment evidence and keep only the live demo environment running where examiner expectations permit. Plans alone show intent. They cannot prove that three environments were created.
- Resolve the TLS prerequisite early. Identify a controlled hostname and a matching certificate for the ALB, decide how to secure the target hop, and verify MySQL with the RDS CA. Document each hop and any residual gap. Expose only synthetic exam data. Keep DB liveness out of the ASG health check so a DB outage does not trigger fleet-wide replacement. Report DB readiness separately.
- Budget for ALB, public IPv4, NAT hours/data, EC2/EBS, RDS storage/runtime, secret, logs, alarms, dashboard, S3 and DynamoDB. Record steady and rollout capacity. Check the estimate before spending. Defer blue-green fleets, containers, golden AMIs and a second pipeline engine.

## Phases, ownership and exit checks

| Phase | Work and owner | Exit evidence before advancing |
|---|---|---|
| 1 · Local foundation | M1 starts Git, ignore rules, version pins, backend bootstrap and role design. Team agrees module inputs/outputs, region, naming, certificate availability and Git branch workflow. | Review bootstrap code, safe Git staging and backend-free validation. |
| 2 · Three-tier stack | M1 builds network, root wiring, environment guards and tfvars. M2 builds launch template, ASG, ALB integration, DB and secret access. | Modules compose without dependency cycles. Validate workload configuration and review ingress/egress and IAM. |
| 3 · Student application | M2 builds Flask routes, parameterized SQL, health and DB readiness, service startup and version reporting. | Local route tests and disposable MySQL integration test cover add/list/delete and unavailable DB. |
| 4 · Delivery and operations | M3 builds CI, trusted OIDC plan job, versioned release, rolling deploy/rollback, logs, dashboard, alarms and SNS. M1 reviews IAM, M2 verifies app packaging. | Passing CI, security findings triaged, reproducible artifacts, no deployment from untrusted PRs. README, diagram and calculator estimate ready. |
| 5 · Approved rehearsal and exam | M1 bootstraps backend and demonstrates identity, environments and lock. M2 demonstrates records and health. M3 demonstrates release, rollback, notification and recovery. | Dated, sanitized evidence plus successful repeat plan. Confirm each member can explain their part. |
| 6 · Approved cleanup | M1 inventories every workspace and tears down workloads first. M2 verifies DB, snapshots, ENIs and volumes. M3 verifies telemetry, artifacts and CI access. | Inspect residual tagged and untaggable resources, logs, secrets, snapshots, public IPs and bucket versions/delete markers. Remove project-owned backend last, preserving shared account roles/providers. Capture cleanup evidence. |

## File and command guide for the viva

| Planned file or command | Purpose |
|---|---|
| `bootstrap/` and `infra/backend.tf` | Create the backend before the workload can use it. Keep environment-specific backend coordinates separate from credentials. |
| `infra/main.tf`, `variables.tf`, `outputs.tf`, `versions.tf` | Connect child modules, validate inputs, expose safe outputs and constrain Terraform/provider versions. |
| `infra/modules/{network,compute,database}/` and `infra/env/*.tfvars` | Reuse one topology and supply reviewed nonsecret environment values. |
| `app/`, `tests/`, `.github/workflows/` | House the service, executable behavior checks and CI/CD definition. |
| `.gitignore` and `.terraform.lock.hcl` | Exclude state, plans, caches, credentials and private local overrides. Commit the provider lock file for each root and the intended sanitized tfvars. |
| `README.md` and `PROJECT_CONTEXT.md` | README is the examiner's reproduction guide. Context records decisions, owners, checks and pending work after each phase. |
| `terraform fmt -check -recursive`, `terraform init -backend=false`, `terraform validate` | Check style, install declared dependencies without connecting the backend, then check internal consistency in each root. |
| `terraform workspace show` and `terraform plan -var-file=env/dev.tfvars` | Confirm selected state and preview the corresponding workload changes after backend initialization. |
| `pytest` and `checkov -d infra` | Exercise app behavior and scan workload IaC. Scan bootstrap separately too. |
| `git diff --staged` and `git log --oneline --all --graph` | Inspect exactly what will be committed and explain the team's integration history. |

## Workstation and progress

Confirmed on Windows using local version commands and Python module discovery: Terraform 1.14.7, AWS CLI 2.28.11, Git 2.51.0.windows.1, Python 3.13.1 and pip 26.3. Flask and boto3 are discoverable. pytest, PyMySQL and Checkov are absent from this interpreter. GitHub CLI was absent from PATH and is optional. The project directory had no Git repository. AWS role access, GitHub permissions, region, certificate and service quotas remain unverified. During implementation use project-isolated dependencies and a separately supported Checkov runtime or pinned CI scanner.

Phase 1 initialized Git on main and added ignore rules, bootstrap HCL, the provider lock file and a README with the IAM design, module handoffs and local validation commands. Terraform 1.14.7 installed signed hashicorp/aws 6.75.0 using backend-free initialization. Recursive formatting and provider schema validation passed. Git ignore probes covered state, backups, saved plans, private tfvars and credentials. The provider lock and approved environment tfvars paths are eligible for tracking.

The region and account ID are required deployment inputs, left for the team to select. Use a protected state path outside OneDrive for live bootstrap. Phase 1 used local checks only. AWS permissions, resource creation and lock behavior await approved rehearsal. Next decision is confirmation for Phase 2 (workload Terraform).

Follow-up CLI check: the default profile authenticated successfully with STS GetCallerIdentity in the current shell. The configured region is ap-south-1. The active identity is an IAM user. Before a live Terraform plan, select an assumed-role session and verify its identity. Provisioning permissions remain untested.

## Phase 2 completion

Implemented the workload root, S3 backend configuration, dev/test/prod tfvars, restricted per-tier security groups and three reusable modules under infra/. The network uses six subnets and a single NAT. Compute uses HTTPS on both ALB hops, an EC2 instance role and an ELB-health-aware ASG. The database uses private encrypted Single-AZ MySQL with RDS-managed credentials and mandatory TLS. Mumbai is the default region, matching the CLI. Inputs still require an explicit account, restricted examiner CIDR, certificate ARN, release bucket and commit SHA.

Formatting, backend-free provider initialization and schema validation passed. Mock-provider plan tests passed for all three environments (nine checks). Separate negative runs rejected dev tfvars in both default and prod. No AWS role was assumed and no live resources or remote workspaces were created. IAM permissions, TLS/DNS, instance startup, DB connectivity and availability of the selected RDS class/version in-region remain live checks.

Next decision is Phase 3, the Flask application and installer. Match the runtime contract in the README, including HTTPS port 8443, /health and runtime.json. The pipeline, logging permissions and alarm resources belong to Phase 4. The release object and certificate must exist before a live workload deployment.

## Phase 3 website

Verified the browser preview on http://127.0.0.1:5080/ and its live DB readiness response. A separate Ubuntu Python 3.12 smoke test started two Gunicorn workers and received a successful /health response over locally verified HTTPS.

Implemented the browser-based CampusStack student register using Flask, HTML/CSS and MySQL. The page displays the environment, release version and DB status. Form writes validate the request origin and use parameterized SQL. Duplicate roll numbers return 409. DB outages return 503 for the roster API and readiness while /health stays available. The EC2 assembly includes an Amazon Linux installer, a Gunicorn systemd unit and an RDS CA download for verified TLS. The launch template already supplies runtime configuration and the release location.

Local checks passed on Windows with Python 3.13 and disposable MySQL 8.0.44. Five pytest tests cover the register lifecycle, persistence across app creation, duplicate and invalid input, safe rendering, cross-origin rejection, outage behavior, DB-independent health and the mocked secret lookup. The real database test verifies an encrypted session. Bash syntax passed for the installer. The local website preview uses loopback and temporary MySQL storage; it does not need AWS credentials. Live AL2023 installation, instance-role access and RDS MySQL 8.4 behavior await an approved deployment. The current release contract uses the environment's managed master secret for synthetic exam records. Next phase is CI/CD and observability after confirmation.

### Frontend revision

The register is now a static HTML, CSS and JavaScript frontend backed by the Flask JSON API. The browser edits records through /api/students and fetches release metadata from /health. Removed the Jinja page and its form handlers. The API, frontend and service still ship in the same EC2 release archive. Five API and MySQL tests passed. A headless Edge browser verified add, duplicate rejection, persistence after reload, literal rendering of angle brackets, deletion, simulated outage and recovery. The revised local preview used port 5081 to preserve the earlier preview session. No AWS operations were performed.

## Phase 4 completion

CI now defines format, schema and mocked plan checks, application tests, artifact packaging and per-root Checkov report uploads. A separate, manually dispatched workflow uses protected GitHub environments and Terraform-managed OIDC roles. It can publish the first SHA-addressed release, roll out a new release to an existing workload, or redeploy a previously published SHA. The saved-plan guard permits only in-place updates to the existing launch template and Auto Scaling group. The workflow verifies refresh completion and the launch template version of a healthy ALB target. The bootstrap operator still creates the first workload.

Added CloudWatch Agent collection for EC2 application output, a per-workspace log group, dashboard and healthy-target and 5xx alarms. SNS receives alarm notifications. Set an email and confirm the subscription during the rehearsal.

Local checks passed for recursive formatting, validation of both Terraform roots, nine mocked workspace tests, five app tests including disposable MySQL, workflow YAML parsing, shell and JavaScript syntax, and four synthetic release-plan guard cases. Checkov 3.2.495 reported 38 passes and 12 findings in bootstrap and 86 passes and 21 findings in infra, with zero parsing errors. JUnit output was verified. Findings remain visible in report-only CI, including demo retention, available AZ redundancy and optional logging and encryption controls.

Nothing was pushed to GitHub or provisioned in AWS. Before live use, configure the protected GitHub environments and take the approved operator through bootstrap, publish and the initial workspace apply. Verify OIDC permissions, actual rolling deployment and rollback, agent log ingestion, SNS delivery, state locking and final cleanup during the approved rehearsal.

## Phase 5 rehearsal preparation

- GitHub configuration is pending the repository destination and authorized access. The local checkout has no remote. Create `dev`, `test` and `prod` with releases restricted to `main`. Add reviewer protection where the repository plan supports it.
- The default AWS profile is the only configured profile. The IAM role listing returned no names matching CampusStack or Terraform. Obtain the approved operator role ARN or IAM Identity Center profile. The GitHub OIDC delivery roles are for workflow jobs.
- A read-only Mumbai check returned no issued ACM certificate. The expected S3 state bucket and DynamoDB table could not be accessed with the default profile. Verify them under the operator role. The first live Dev workload plan also needs an issued certificate ARN, approved examiner CIDR and published release SHA.
- The mock Dev workload plan returned 46 additions, zero changes and zero deletions. This includes 21 network resources, 9 security groups and rules, 8 compute resources, 3 database resources and 5 monitoring resources. An SNS email subscription was omitted because the optional alert email was unset. All three Terraform tests passed. Bootstrap resources are planned independently.
- No provisioning, remote state write or GitHub modification was performed. Complete role and repository setup, then review a live bootstrap plan if the backend is absent. Wait for explicit approval before creating the backend or workload.

### GitHub environment setup

Connected local origin to the supplied public Nidhish2006/DevOps_ESE repository. Verified GitHub admin access and created dev, test and prod with deployment branch rules allowing only main. Repository publication, reviewer configuration and environment variables are pending. The current AWS identity is IAM user cli_user with AdministratorAccess attached. The account role list contained only AWS service-linked roles. A human-assumable operator role or IAM Identity Center session is required before the live bootstrap plan. No AWS resources were created.

Set and verified AWS_REGION (ap-south-1) and LOCK_TABLE (campusstack-state-locks) in all three GitHub environments. Account-specific deployment settings remain pending. The mocked bootstrap plan passed with 18 additions, zero changes and zero deletions. It includes the state bucket, release bucket, DynamoDB table, GitHub OIDC provider and per-environment delivery roles and policies. The separate Dev plan remains a mocked rehearsal preview. The local execution permissions changed. The user's AWS provisioning approval remains a separate prerequisite.

With explicit approval, created the CampusStackOperator IAM role, scoped its trust to cli_user and verified its assumed-role session through STS. The role had no write policy at plan time. Terraform 1.14.7 and AWS provider 6.75.0 generated a live Mumbai bootstrap plan with 18 additions, zero changes and zero deletions. The reviewed plan and saved binary are under the operator's local AppData CampusStack directory, alongside the designated private state path.

### Bootstrap applied · 14 December 2026

Applied the authorized bootstrap in ap-south-1 using CampusStackOperator with an inline policy scoped to the bootstrap resources. The first apply created seven resources and stopped during post-create S3 reads. Verified ownership tags on both buckets, corrected the scoped S3 read permission and retained the original buckets in state. A continuation plan contained only the remaining 11 approved creations and applied successfully. State records all 18 resources and has no tainted instances. Both buckets have versioning, SSE-S3 and public access blocked. The DynamoDB table is active with LockID as its partition key.

Set and verified AWS_ACCOUNT_ID, DELIVERY_ROLE_ARN, STATE_BUCKET and ARTIFACT_BUCKET in the three GitHub environments using the bootstrap outputs. The repository code is still local. The Dev workload still needs an issued Mumbai ACM certificate, examiner CIDR and a published release. Dev infrastructure has not been provisioned.

### Infrastructure-only rehearsal mode

The examiner demonstration can use `infrastructure_demo=true`. This mode uses an internal HTTP ALB limited to the VPC CIDR and leaves the Auto Scaling group at zero capacity. ACM, examiner CIDR and release inputs are optional in this mode. The usual HTTPS and release path remains the default for a working application demonstration. Monitoring resources remain in the graph and intentional empty-fleet notifications are disabled. The mock Dev rehearsal plan showed 46 additions, zero changes and zero deletions. Schema validation and twelve mock tests passed across the three workspaces. AWS was untouched by this change. The live workload plan still requires operator access to the workload backend and necessary AWS read permissions.

### Live Dev plan · 14 December 2026

Granted CampusStackOperator planning access for the Dev state object and its DynamoDB lock and digest keys, plus regional planning reads. Initialized the live S3 and DynamoDB backend, created the dev workspace and saved a live plan under the operator's local AppData CampusStack directory. Terraform proposed 46 additions, zero changes and zero deletions. Verified the planned internal HTTP listener, zero EC2 capacity and private db.t4g.micro MySQL instance. AWS lists MySQL 8.4 with gp3 for this class in Mumbai. The plan needs no ACM certificate, examiner CIDR or release artifact. Workload infrastructure remains pending explicit apply approval.

### Live Dev website rehearsal plan

The demonstration now calls for an actual website as well as a live apply. The alternate Dev plan enables `infrastructure_demo=true` and `rehearsal_website=true`. It keeps the ALB internal, runs one private app instance, and permits browser access through a Systems Manager tunnel to the ALB. The browser uses a loopback URL, the ALB uses HTTPS to the app, and MySQL uses verified TLS. The ALB preserves the browser Host value and the app trusts the ALB protocol header in this mode, so the same-origin check still protects student writes.

The fresh live plan contains 48 additions, zero changes and zero deletions. The two additions beyond the infrastructure-only plan are the SSM managed-policy attachment and the app-to-ALB tunnel security group rule. The plan and release archive for commit f48dde5 are stored together in the operator's local AppData CampusStack directory. Six application tests passed, including MySQL and the forwarded-origin check. The Windows Session Manager installer requires local administrator rights. A user-local WSL AWS CLI and Session Manager plugin were verified with the operator role.

After approval, published the exact release archive to the existing S3 bucket, verified its checksum and granted the operator Dev creation and tunnel permissions. A concurrent plan against the live Dev workspace failed while the approved apply held the DynamoDB lock. The transcript is saved as dev-lock-conflict.txt alongside the private plan.

The approved Dev apply completed with 48 additions, zero changes and zero deletions. A repeat plan using the saved release, region and mode acquired the lock and returned no changes. Opened the Session Manager tunnel through WSL on localhost port 5082. Verified the deployed commit via /health, MySQL readiness via /ready and the complete browser flow through the private ALB. The synthetic record persisted across a reload and was deleted after the screenshot. Verified a healthy ALB target and application log ingestion into CloudWatch. The apply and repeat-plan transcripts and screenshot are saved alongside the plan in AppData. The tunnel is running for the demonstration. Dev and bootstrap teardown await separate approval.

Added the exam walkthrough and terminal setup helper. The live apply demonstration changes the healthy-targets widget label through a Terraform variable. Verified an interactive plan of zero additions, one dashboard update and zero deletions. A concurrent Dev plan failed on the DynamoDB lock while the first apply waited for approval. Cancelled the test apply normally so the label change remains available for the exam. Verified that the deployed dashboard retains its original label and that the website database is connected.

Added role-specific viva guides under docs/viva and the presenter order in EXAM_DEMO.md. Reverified the live campusstack-dev dashboard, its three widgets, both CloudWatch alarms in OK, one application log stream and the connected website. Individual contribution claims should reflect each member's actual work, reviews and tests.

### AWS teardown complete · 14 December 2026

Verified Dev teardown, including the EC2 fleet, EBS volume, Elastic IP, NAT gateway, ALB, RDS instance and snapshots, managed database secret, and monitoring resources. After the versioned buckets were emptied and the bootstrap destroy completed, verified that both buckets, the DynamoDB lock table, the GitHub OIDC provider, the delivery roles and CampusStackOperator were absent. Local bootstrap state records zero managed resources. Private plan transcripts and the rehearsal evidence remain in the local CampusStack AppData directory.
