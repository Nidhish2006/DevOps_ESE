# CampusStack live examination walkthrough

The shared bootstrap and Dev website are deployed in Mumbai. The initial full deployment is recorded in the [apply transcript](<C:/Users/Nidhish Sharma/AppData/Local/CampusStack/dev-web-plan-3c57twtv/dev-web-live-apply.txt>). For the live part, apply a dashboard label change while the website stays available.

## Team order

| Step | Presenter | Show |
|---:|---|---|
| 0 | All | Before the exam, open the website, AWS Console in Mumbai, the dashboard, and two PowerShell terminals in `infra/`. Load the Dev profile in both terminals. |
| 1 | [Member 1](docs/viva/member-1-infrastructure.md) | Explain UC02, show the architecture, modules, S3 state, DynamoDB and the assumed role. Show the original 48-resource apply transcript. |
| 2 | Members 1 and 3 | Member 1 starts the interactive apply. Member 3 runs the competing plan while the prompt waits. Member 1 approves the dashboard update. Member 3 repeats the plan to show the lock release and **No changes**. |
| 3 | [Member 2](docs/viva/member-2-application.md) | Show the live website and deployed version, connect it to the architecture, then add, refresh and delete a synthetic student. Show both health endpoints. |
| 4 | [Member 3](docs/viva/member-3-delivery-observability.md) | Show the changed dashboard label, healthy target, 5xx, latency, CloudWatch Logs, alarms and SNS topic. Explain OIDC, Checkov and rollback using the workflow files. |
| 5 | Member 1 | Close with cost and cleanup. Preview the Dev destroy if asked. Keep the site available until the team finishes its demonstration. |

## 1. Explain the architecture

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

Show the `bootstrap/` root and `infra/modules/{network,compute,database}/`. Explain that both roots have their own state. Show the Dev state object in the versioned S3 bucket, the `LockID` key in DynamoDB, and the Dev, Test and Prod tfvars files. Dev is live. Use the locally validated configurations to explain Test and Prod.

## 2. Demonstrate plan, lock contention and live apply

Open two VS Code PowerShell terminals in `infra/`. In **both terminals**, run:

```powershell
& ..\tools\Enter-DevDemo.ps1
$demoTitle = '-var=dashboard_health_title=Healthy targets | UC02 live apply'
terraform workspace show
```

In **terminal A**, run `terraform validate`, then start an interactive apply:

```powershell
terraform apply '-var-file=env/dev.tfvars' $demoTitle
```

Show the proposed update to `aws_cloudwatch_dashboard.app` and confirm the summary is **0 to add, 1 to change, 0 to destroy**. Pause at `Enter a value:`. If the summary differs, enter `no` and inspect the proposed changes. If the title was already applied, choose a fresh title in both terminals and retry.

While terminal A is waiting, run this in **terminal B**:

```powershell
terraform plan -input=false -lock-timeout=0s '-var-file=env/dev.tfvars' $demoTitle
```

Show the state-lock error. It should identify `OperationTypeApply` and the Dev state key. The failed command is expected. Return to **terminal A**, type `yes`, and show the apply result. Open the CloudWatch dashboard named `campusstack-dev` and show the updated widget label.

Run the same plan again in **terminal B** to show that the lock is released and that the applied configuration matches:

```powershell
terraform plan -input=false -lock-timeout=0s '-var-file=env/dev.tfvars' $demoTitle
```

The expected result is **No changes**. If you want a separate preview before the apply, use that same plan command in terminal A before starting the interactive apply. If you want the initial deployment output, open the transcript. The first apply created 48 resources, and the live dashboard apply updates one existing resource.

## 3. Demonstrate the website

On this PC, open [CampusStack Dev](http://127.0.0.1:5082/). If the tunnel has closed, open a separate PowerShell terminal, run the following, and leave the terminal open:

```powershell
wsl -d Ubuntu -- bash '/mnt/c/Users/Nidhish Sharma/AppData/Local/CampusStack/dev-web-plan-3c57twtv/open-dev-tunnel.sh'
```

Show the Dev environment, deployed commit and connected database. Add a synthetic student with a unique roll number, refresh to demonstrate persistence, and delete the record. Show the difference between the two health endpoints:

```powershell
Invoke-RestMethod 'http://127.0.0.1:5082/health'
Invoke-RestMethod 'http://127.0.0.1:5082/ready'
```

Point to the healthy ALB target and the `/campusstack/dev/app` CloudWatch log group. The browser reaches the internal ALB through the SSM tunnel. The ALB connects to the app on HTTPS 8443, and the app connects to private RDS using verified TLS. The deployed [CloudWatch dashboard](https://ap-south-1.console.aws.amazon.com/cloudwatch/home?region=ap-south-1#dashboards:name=campusstack-dev) shows healthy targets, application 5xx and p95 target latency. Switch the AWS Console to Mumbai if it opened in another region.

## 4. Close with delivery and cleanup

Show the Git history and YAML for the CI checks, OIDC release and rollback. Describe these as workflow definitions. The live release used the versioned S3 artifact, and the current rehearsal does not include a GitHub Actions workflow run or SNS email delivery. Use the AWS Pricing Calculator estimate if available. Show the Dev cleanup command as a preview if asked, with the same terminal setup and variables:

```powershell
terraform plan -destroy -input=false '-var-file=env/dev.tfvars' $demoTitle
```

The preview leaves the website running. Perform the approved teardown after the evaluation, with the Dev workload first and the bootstrap resources last.
