# Member 2 · Compute, database and student website

**Own the browser demonstration.** Trace a student record from the browser through the load balancer, application server and MySQL. Add one synthetic record, reload to demonstrate persistence, and delete it.

## What this workstream delivered

| Area | What to explain | Where to show it |
|---|---|---|
| Compute | The Dev rehearsal runs one private EC2 app instance in an Auto Scaling group. The internal ALB forwards to HTTPS port 8443 and checks `/health`. The launch template uses Amazon Linux 2023, IMDSv2 and encrypted EBS. | [Compute module](../../infra/modules/compute/main.tf) |
| Installation | EC2 pulls the commit-addressed release from S3, starts the CloudWatch Agent and installs the systemd-managed Gunicorn service. The instance role gives access to the release, its database secret and logging destinations. | [EC2 startup](../../infra/modules/compute/startup.sh.tftpl) · [Installer](../../app/install.sh) · [systemd service](../../app/campusstack.service) |
| Database | RDS MySQL is private and encrypted. Its subnet group spans two Availability Zones, and the rehearsal uses Single-AZ RDS. RDS manages the credential in Secrets Manager, and the application verifies the server certificate and hostname. | [Database module](../../infra/modules/database/main.tf) · [Flask API](../../app/campusstack.py) |
| Browser and API | HTML, CSS and JavaScript render the page. Flask serves the student JSON endpoints and uses parameterized SQL. The page shows the environment, commit and connection status. | [Frontend](../../app/static/index.html) · [JavaScript](../../app/static/register.js) · [Tests](../../tests/) |

## What to show live

1. Open [CampusStack Dev](http://127.0.0.1:5082/) on the exam PC. Point out **dev**, the displayed release version and **Connected**.
2. Add a synthetic student with a unique roll number. Reload the page, show the same record, then delete it.
3. Show the two checks in PowerShell:

   ```powershell
   Invoke-RestMethod 'http://127.0.0.1:5082/health'
   Invoke-RestMethod 'http://127.0.0.1:5082/ready'
   ```

4. Show the healthy ALB target in EC2 → Target Groups → `campusstack-dev` → **Targets**. If the site is unreachable, use the [tunnel reopen command](../../EXAM_DEMO.md#3-demonstrate-the-website).

## Viva questions

- **What is the browser route?** Local browser → Session Manager tunnel via the managed EC2 instance → internal ALB → app instance → private RDS.
- **Why split health and readiness?** `/health` checks the app process. `/ready` checks the database, so a database outage can be investigated separately from an unhealthy app process.
- **Where is the password?** RDS manages it in Secrets Manager and the app retrieves it at runtime through the instance role. The rehearsal uses that managed master credential with synthetic data.
- **How do you know persistence works?** A student created in the browser appeared after loading the page again, and the live delete was verified against the same database.

**Evidence to review before the exam:** Git commits `fd56bd0`, `c27aae6`, `89d531f` and `f48dde5`. These identify project changes. Use your actual edits, reviews, tests and demo contributions when answering individual-credit questions.
