# DynamoDB to PostgreSQL RDS Pipeline with Terraform and AWS Glue.

> **PUBLIC DOCUMENTATION:** IDs, account numbers, bucket names, and endpoints below are illustrative placeholders. Actual values are stored only in local `README.private.md` (ignored by Git).

> **Project status (21 December 2026):** Infrastructure and Glue JDBC connection created. **Glue ETL job creation is blocked** by an AWS Organizations permission restriction (`glue:CreateJob = explicitDeny`). The pipeline has **not** run end to end. This README documents the intended architecture, completed work, remaining steps, and the blocker accurately.

## 1. Goal

Build an AWS data pipeline that reads employee records from **Amazon DynamoDB**, transforms them using **AWS Glue (Spark ETL)**, and writes them to a private **Amazon RDS for PostgreSQL** database. Provision infrastructure incrementally using **Terraform on Windows PowerShell**.

Sample data: two records in DynamoDB table `employees`, with fields `employee_id`, `name`, `department`, and `salary`.

## 2. Logical data flow

```mermaid
flowchart LR
    D[(DynamoDB<br/>employees)] -->|Read / Scan| G[AWS Glue Spark ETL<br/>planned, blocked]
    G -->|Transform fields / types| J[JDBC writer]
    J -->|TCP 5432| R[(RDS PostgreSQL<br/>employeedb.employees)]
    S[Secrets Manager<br/>RDS credentials] -->|GetSecretValue| G
    B[(S3 assets bucket<br/>glue_job.py)] -->|Read script| G
```

**Note:** This is the *target* flow, not a successful job execution.

## 3. Network and security architecture

```mermaid
flowchart TB
  subgraph AWS[Account 123456789012 · ap-southeast-2]
    D[(DynamoDB employees<br/>regional service)]
    S3[(S3 Glue assets<br/>regional service)]
    SM[Secrets Manager<br/>RDS master secret]
    subgraph VPC[VPC 10.0.0.0/16]
      RT[Private route table]
      subgraph A[Private subnet 1 · 10.0.1.0/24]
        G[Glue worker ENIs<br/>planned]
      end
      subgraph B[Private subnet 2 · 10.0.2.0/24]
        R[(RDS PostgreSQL<br/>private instance)]
      end
      DE[DynamoDB gateway endpoint]
      SE[S3 gateway endpoint]
      SME[Secrets Manager interface endpoint<br/>private DNS]
      RT --- DE
      RT --- SE
      G -->|TCP 5432; postgres SG allows glue SG| R
      G -->|HTTPS 443| SME
    end
    DE --> D
    SE --> S3
    SME --> SM
  end
```

The diagram shows **logical placement**: the RDS instance may be placed in either of the two private subnets by AWS, and the Secrets Manager interface endpoint uses endpoint ENIs. The DB subnet group spans two Availability Zones; Glue's JDBC connection is configured for subnet 1. Neither subnet has a NAT Gateway or public internet route in this project. Gateway endpoints are associated with the private route table.

### Security groups

| Group | ID | Key rule |
|---|---|---|
| Glue | `sg-EXAMPLE-GLUE` | Self-referencing inbound TCP 0–65535 for Glue workers; outbound allowed |
| PostgreSQL | `sg-EXAMPLE-POSTGRES` | Inbound TCP 5432 **only from Glue SG** |
| Secrets endpoint | `sg-EXAMPLE-SECRETS` | Inbound TCP 443 from Glue SG |

RDS is **not publicly accessible**. Local `psql` on a laptop cannot connect without a secure private access method. AWS Glue uses VPC network interfaces to reach the database.

## 4. Provisioned resources (identifiers sanitized)

| Component | Terraform resource | Name / identifier | Status |
|---|---|---|---|
| VPC | `aws_vpc.pipeline_vpc` | `vpc-EXAMPLE` | Created |
| Private subnet 1 | `aws_subnet.private_subnet_1` | `subnet-EXAMPLE-A` | Created |
| Private subnet 2 | `aws_subnet.private_subnet_2` | `subnet-EXAMPLE-B` | Created |
| Route table | `aws_route_table.private_rt` | `rtb-EXAMPLE` | Created |
| DynamoDB | `aws_dynamodb_table.employees` | `employees` | Created; 2 items inserted |
| RDS | `aws_db_instance.postgres` | `pipeline-postgres-db`, DB `employeedb` | Created |
| Glue IAM role | `aws_iam_role.glue_role` | `pipeline-glue-service-role` | Created |
| S3 bucket | `aws_s3_bucket.glue_bucket` | `YOUR-GLUE-ASSETS-BUCKET` | Created |
| S3 endpoint | `aws_vpc_endpoint.s3` | `vpce-EXAMPLE-S3` | Created |
| DynamoDB endpoint | `aws_vpc_endpoint.dynamodb` | `vpce-EXAMPLE-DYNAMODB` | Created |
| Secrets endpoint | `aws_vpc_endpoint.secretsmanager` | `vpce-EXAMPLE-SECRETS` | Created |
| Glue JDBC connection | `aws_glue_connection.postgres_connection` | `pipeline-postgres-connection` | Created; properties verified |
| Glue ETL job | `aws_glue_job.dynamodb_to_postgres` | `dynamodb-to-postgres-job` | **NOT created: AccessDenied** |

RDS endpoint: `YOUR-RDS-ENDPOINT:5432`.

The RDS master password is AWS-managed in Secrets Manager. **Do not copy secret values into this repository or the README.** The secret ARN can be obtained with `terraform output postgres_secret_arn`.

## 5. Repository layout

```text
aws-terraform/
├── provider.tf
├── vpc.tf
├── subnets.tf
├── routes.tf
├── security_groups.tf
├── dynamodb.tf
├── rds.tf
├── iam.tf
├── s3.tf
├── vpc_endpoints.tf
├── glue_connection.tf
├── glue_job.tf              # Planned Glue job; apply currently fails
├── outputs.tf
├── glue_job.py              # ETL prototype; not successfully executed
├── .terraform.lock.hcl      # Commit to source control
└── README.md
```

Terraform loads **all `.tf` files in the current directory** into one root module and state. The file boundaries organize resources, not independently executable units. Add and apply resources incrementally, reviewing each plan. Never use `terraform apply file.tf`.

Suggested `.gitignore`:

```gitignore
.terraform/
*.tfstate
*.tfstate.*
crash.log
*.tfplan
*.tfvars
*.tfvars.json
employee.json
```

Keep `.terraform.lock.hcl` tracked. If your `employee.json` contains only public sample data it can be committed separately, but never commit credentials or production data.

## 6. Prerequisites

- Terraform CLI installed on Windows (used: Terraform v1.17.2).
- AWS CLI v2 and credentials configured as profile `terraform-user`.
- AWS provider pinned in `provider.tf` to compatible `hashicorp/aws` 6.x.
- Region `ap-southeast-2` (Sydney), account `123456789012`.
- AWS permissions to create the relevant resources; **Glue job creation is currently denied by organization policy**.

```powershell
aws sts get-caller-identity --profile terraform-user
terraform version
terraform init
terraform fmt
terraform validate
terraform plan
```

Check for unexpected **destroy** or **replace** actions before applying.

## 7. Build sequence and dependencies

```mermaid
flowchart TD
 P[Provider / AWS profile] --> V[VPC]
 V --> N[Two private subnets]
 N --> RT[Private route table + associations]
 V --> SG[Glue and RDS security groups]
 P --> D[DynamoDB employees]
 N --> DB[DB subnet group + RDS PostgreSQL]
 SG --> DB
 D --> IAM[Glue IAM role and read policy]
 DB --> IAM
 RT --> EP[S3 / DynamoDB gateway endpoints]
 N --> EP
 SG --> EP
 IAM --> C[Glue JDBC connection]
 DB --> C
 EP --> C
 C --> JOB[Glue ETL job: blocked]
 IAM --> JOB
```

### Terraform apply loop

```powershell
cd C:\aws-terraform
terraform fmt
terraform validate
terraform plan
terraform apply
terraform output
```

`terraform output` shows the IDs and endpoint of resources already in Terraform state. A successful `plan` does **not** mean the AWS API will authorize `apply`.

## 8. DynamoDB source

- Table: `employees`
- Billing mode: `PAY_PER_REQUEST`
- Partition key: `employee_id` (String)
- Example item: `employee_id=E001`, `name=Ravi`, `department=IT`, `salary=50000` (Number)
- Two sample items were inserted using AWS CLI. Use JSON files with `file://` in PowerShell to avoid shell quoting problems.

```powershell
aws dynamodb scan `
  --table-name employees `
  --region ap-southeast-2 `
  --profile terraform-user
```

The IAM role has `dynamodb:DescribeTable` and `dynamodb:Scan` permissions on the source table. For a production-sized dataset, prefer Glue's distributed DynamoDB connector over a single-driver `boto3` scan.

## 9. PostgreSQL target

- Engine: PostgreSQL on RDS
- Instance: `db.t3.micro`, 20 GiB `gp3`, single AZ (learning setup)
- DB: `employeedb`
- User: `postgres`, master password managed by Secrets Manager
- Private DB subnet group spans both private subnets
- Port: `5432`, allowed from Glue SG only

Intended destination schema:

```sql
CREATE TABLE IF NOT EXISTS employees (
  employee_id VARCHAR(64) PRIMARY KEY,
  name TEXT,
  department TEXT,
  salary NUMERIC(12,2)
);
```

**Not yet verified:** The PostgreSQL `employees` table has not been confirmed to exist. A Spark JDBC writer can create a table when missing if permissions allow, but automatic table creation may not establish the desired primary key. Create the table explicitly through a secure private connection before a production-style run.

## 10. Glue connection and job design

### JDBC connection (created)

- Name: `pipeline-postgres-connection`
- Type: `JDBC`
- URL: `jdbc:postgresql://YOUR-RDS-ENDPOINT:5432/employeedb`
- `SECRET_ID`: ARN of RDS-managed secret
- Subnet: `subnet-EXAMPLE-A`
- Security group: `sg-EXAMPLE-GLUE`

Verified via:

```powershell
aws glue get-connection `
  --name pipeline-postgres-connection `
  --region ap-southeast-2 `
  --profile terraform-user `
  --query "Connection.ConnectionProperties"
```

Both `JDBC_CONNECTION_URL` and `SECRET_ID` were present. **This verifies metadata, not successful database authentication.**

### Planned ETL job (blocked)

- Name: `dynamodb-to-postgres-job`
- Glue 5.0, Spark/Python (`glueetl`)
- Worker type: `G.1X`; workers: `2`; timeout: `30` minutes
- Role: `pipeline-glue-service-role`
- Script location: `s3://YOUR-GLUE-ASSETS-BUCKET/scripts/glue_job.py`
- Connection: `pipeline-postgres-connection`
- Runtime parameter: `--SECRET_ARN` (ARN only, never password)

The prototype `glue_job.py` reads DynamoDB via `boto3`, maps to a Spark DataFrame, fetches credentials from Secrets Manager, and appends via JDBC. It has **not been run or validated end to end**. Repeated append runs can create duplicate employee rows or primary-key conflicts. Before production use, implement an idempotent upsert/merge and robust retries, logging, schema checks, and pagination/error handling.

### Script upload / verification

```powershell
$bucket = terraform output -raw glue_s3_bucket_name
aws s3 cp .\glue_job.py "s3://$bucket/scripts/glue_job.py" `
  --region ap-southeast-2 --profile terraform-user
aws s3 ls "s3://$bucket/scripts/" `
  --region ap-southeast-2 --profile terraform-user
```

The Terraform job definition references the S3 path but does **not** upload the script by itself. Verify the object exists before running a job.

## 11. Current blocker: AWS Glue CreateJob denied

Terraform `apply` failed:

```text
Error: creating Glue Job (dynamodb-to-postgres-job)
AccessDeniedException: Account 123456789012 is denied access.
```

Creating/saving a job through **AWS Glue Studio Visual ETL** failed with the same `createJob: AccessDeniedException`. The IAM user has the AWS-managed `AdministratorAccess` policy, but IAM simulation reported:

```json
{
  "EvalActionName": "glue:CreateJob",
  "EvalDecision": "explicitDeny",
  "OrganizationsDecisionDetail": {
    "AllowedByOrganizations": false
  }
}
```

`iam:PassRole` was simulated as allowed. AWS Organizations management account: `999999999999`; workload account: `123456789012`. This indicates an **Organizations policy restriction**, which IAM AdministratorAccess cannot override. The exact policy and whether it is a Free Plan guardrail have **not** been independently confirmed. Signing in as root in the workload/member account or switching from Terraform to Visual ETL does not bypass an SCP.

### Support case

An AWS Basic Support case form was prepared with:

- Case type: **Account and billing**
- Service: **Account**
- Category: **Other Account Issues**
- Severity: **General question**
- Communication: **Web**
- Subject: **AWS Glue CreateJob Access Denied on Free Plan**

**Case submission and support response are not confirmed.** Ask AWS whether `glue:CreateJob` is restricted by the Free Plan / organization controls, whether Glue can be enabled **without upgrading**, and what happens to existing resources and promotional credits if an upgrade is necessary. Do not remove organizational guardrails blindly.

## 12. Next steps after AWS authorizes Glue

1. Confirm the support outcome and that `glue:CreateJob` is allowed for the actual job ARN.
2. Check the Glue script is in S3 and all job role permissions are correct.
3. Review `terraform plan` and apply `aws_glue_job.dynamodb_to_postgres`.
4. Verify `aws glue get-job --job-name dynamodb-to-postgres-job --region ap-southeast-2 --profile terraform-user`.
5. Ensure the target table exists with a primary key, and test JDBC connectivity and secret retrieval.
6. Start one controlled job run; monitor Glue job runs and CloudWatch logs.
7. Query `SELECT employee_id, name, department, salary FROM employees ORDER BY employee_id;` in PostgreSQL via a secure private connection. Compare against DynamoDB's two items.
8. Make writes idempotent, add monitoring, and schedule only after manual execution succeeds.

Potential additional work: confirm Glue's S3 script access, network paths for all runtime APIs, secret KMS permissions if a customer-managed key is used, and CloudWatch log permissions. These are **runtime checks**, not explanations for the current CreateJob API denial.

## 13. Cost, safety, and cleanup

- **RDS** charges for instance and storage while provisioned, even when idle.
- **Secrets Manager** secrets and **interface VPC endpoints** can incur charges.
- **S3/DynamoDB gateway endpoints** have no hourly endpoint fee; service requests/storage still may cost money.
- **Glue** charges for job execution when permitted and run.
- Free Plan credits and service restrictions vary; monitor AWS Settings/Billing. Do not assume every resource is free.
- Use a budget/alerts, least-privilege roles, private RDS, and never commit AWS access keys, database passwords, or Terraform state.
- `terraform destroy` deletes managed resources and can remove data. RDS configuration in this learning setup has `skip_final_snapshot = true`, so destruction can cause irreversible data loss. Export or back up anything important first.

## 14. Useful verification commands

```powershell
terraform output
terraform state list
aws sts get-caller-identity --profile terraform-user
aws dynamodb scan --table-name employees --region ap-southeast-2 --profile terraform-user
aws glue get-connection --name pipeline-postgres-connection --region ap-southeast-2 --profile terraform-user
aws iam simulate-principal-policy `
  --policy-source-arn arn:aws:iam::123456789012:user/terraform-user `
  --action-names glue:CreateJob `
  --resource-arns arn:aws:glue:ap-southeast-2:123456789012:job/dynamodb-to-postgres-job `
  --profile terraform-user
```

## 15. References

- [AWS Glue Studio visual ETL](https://docs.aws.amazon.com/glue/latest/dg/author-job-glue.html)
- [AWS Glue DynamoDB connections](https://docs.aws.amazon.com/glue/latest/dg/aws-glue-programming-etl-connect-dynamodb-home.html)
- [AWS Glue JDBC in a VPC](https://docs.aws.amazon.com/glue/latest/dg/connection-JDBC-VPC.html)
- [Glue Secrets Manager credentials](https://docs.aws.amazon.com/glue/latest/dg/connection-properties-secrets-manager.html)
- [AWS Glue IAM troubleshooting](https://docs.aws.amazon.com/glue/latest/dg/security_iam_troubleshoot.html)
- [Terraform AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

---

**Status summary:** Networking, source table, private PostgreSQL instance, IAM role, S3, endpoints, and Glue JDBC connection are created. **No Glue job exists and no DynamoDB-to-PostgreSQL transfer has been demonstrated yet.**
