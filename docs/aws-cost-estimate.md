# AWS cost estimate · CampusStack Dev rehearsal

**Mumbai (`ap-south-1`) · 14 December 2026 · USD.** This estimate models one four-hour rehearsal with one private EC2 instance, one Single-AZ RDS database, one internal ALB and one public NAT gateway. AWS Price List on-demand rates were queried for Mumbai on the estimate date. The table assumes 730 hours per month for storage proration, one LCU throughout the session and 1 GB processed by NAT.

| Meter | Assumed usage | Mumbai rate | Estimated USD |
|---|---:|---:|---:|
| EC2 Linux `t3.micro` | 4 hours | $0.0112/hour | $0.0448 |
| EC2 gp3 root volume | 8 GB × 4/730 month | $0.0912/GB-month | $0.0040 |
| RDS MySQL Single-AZ `db.t4g.micro` | 4 hours | $0.0210/hour | $0.0840 |
| RDS gp3 storage | 20 GB × 4/730 month | $0.1310/GB-month | $0.0144 |
| Internal Application Load Balancer | 4 hours | $0.0239/hour | $0.0956 |
| ALB capacity | 4 LCU-hours | $0.0080/LCU-hour | $0.0320 |
| NAT gateway | 4 hours | $0.0560/hour | $0.2240 |
| NAT data processing | 1 GB | $0.0560/GB | $0.0560 |
| NAT public IPv4 address | 4 hours | $0.0050/hour | $0.0200 |
| **Modeled subtotal** | | | **about $0.57** |

This is a planning estimate. Actual charges depend on billed hours, traffic, taxes, credits and rounding. The subtotal excludes CloudWatch logs, alarms and dashboard usage, Secrets Manager, SNS requests, S3 storage and requests, DynamoDB requests, internet and cross-AZ data transfer, CPU credit charges, and backups above included allowances. The Terraform teardown removes the running services and the retained project storage. See the [cleanup verification](evidence/aws-cleanup-verification.txt).

To reproduce the estimate in the [AWS Pricing Calculator](https://calculator.aws/), select **Asia Pacific (Mumbai)** and use the table's types, quantities and usage assumptions. This document uses AWS Price List rates directly and has no saved Calculator share link. See the [AWS Price List Query API](https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/using-price-list-query-api.html), [Elastic Load Balancing pricing](https://aws.amazon.com/elasticloadbalancing/pricing/) and [Amazon VPC pricing](https://aws.amazon.com/vpc/pricing/).
