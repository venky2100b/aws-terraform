# DynamoDB to PostgreSQL RDS ETL Pipeline with AWS Glue and Terraform

**Status: Successfully tested end to end (December 2026)**  
**Region:** `ap-southeast-2` (Asia Pacific, Sydney)  
**Infrastructure as Code:** Terraform  
**ETL engine:** AWS Glue 5.0, Python / PySpark

## Overview

This project provisions and operates a batch ETL pipeline that reads employee records from **Amazon DynamoDB**, transforms them using **AWS Glue (PySpark)**, and writes them to **Amazon RDS for PostgreSQL**. Terraform manages the AWS infrastructure and the Glue job. An earlier AWS Lambda implementation remains available as a separate alternative; the successful run documented here used Glue.

### Architecture

```mermaid
flowchart LR
    D[(DynamoDB\nemployees)] -->|boto3 Scan| G[AWS Glue 5.0\nPython / PySpark]
    G -->|Spark JDBC append\nTCP 5432| P[(Amazon RDS\nPostgreSQL\nemployeedb.employees)]
    S[Secrets Manager\nRDS credentials] -->|GetSecretValue| G
    B[(S3 bucket\nscripts/glue_job.py)] -->|ETL script| G
    T[Terraform] -.provisions.-> G
    T -.provisions.-> D
    T -.provisions.-> P
    G --> L[CloudWatch Logs]
```

### Network architecture

```mermaid
flowchart TB
    subgraph VPC[Existing VPC - 10.0.0.0/16]
      subgraph Private[Private subnets]
        G[Glue worker ENIs\nGlue security group]
        R[(Private RDS PostgreSQL\nRDS security group)]
      end
      E1[DynamoDB gateway endpoint]
      E2[S3 gateway endpoint]
      E3[Secrets Manager interface endpoint]
    end
    G -->|TCP 5432 allowed by RDS SG| R
    G --> E1
    G --> E2
    G -->|HTTPS 443| E3
    E1 --> D[(DynamoDB)]
    E2 --> S[(S3)]
    E3 --> M[Secrets Manager]
```

The diagrams are logical views; the job uses an existing Glue JDBC connection for VPC placement and security-group selection. Endpoint routing, DNS, and security-group permissions must be configured correctly.

## AWS resources

| Component | Purpose | Configuration |
|---|---|---|
| DynamoDB | Source | Table `employees` |
| AWS Glue | Batch ETL | Job `dynamodb-to-postgres-etl`, Glue 5.0, 2 `G.1X` workers, 10-minute timeout |
| S3 | Script storage | Terraform-managed bucket with prefix `pipeline-glue-assets-`, object `scripts/glue_job.py` |
| Glue JDBC connection | VPC and RDS access | `pipeline-postgres-connection` |
| Secrets Manager | Database credentials | RDS-managed master-user secret passed as `--SECRET_ARN` |
| RDS PostgreSQL | Destination | Database `employeedb`, table `employees`, port 5432 |
| IAM | Least-privilege Glue execution | Role `pipeline-glue-service-role` |
| VPC networking | Private connectivity | Two private subnets, Glue/RDS security groups, DynamoDB/S3/Secrets Manager endpoints |
| CloudWatch | Troubleshooting | Glue execution logs |
| AWS Lambda | Previously working alternative | Separate `dynamodb-to-postgres-lambda` function; not used by this Glue job |

> Public repository safety: actual AWS account IDs, ARNs, RDS hostnames, VPC/subnet/security-group IDs, and secret identifiers are intentionally omitted. Keep those in an untracked private runbook if needed.

## ETL processing

1. Glue loads the Python script from S3.
2. The script uses `boto3` to scan DynamoDB `employees`, including pagination via `LastEvaluatedKey`.
3. It builds a Spark DataFrame with `employee_id` (string), `name` (string), `department` (string), and `salary` (decimal 12,2).
4. It retrieves PostgreSQL credentials from Secrets Manager using the `--SECRET_ARN` job argument.
5. It writes the DataFrame through the PostgreSQL JDBC driver using `.mode("append")`.
6. Glue reports job status and logs; PostgreSQL SQL queries verify the destination data.

**Current behavior:** This is a full-table batch scan, not DynamoDB Streams CDC. `append` does **not** implement upsert or deduplication. Re-running with existing employee IDs may fail on a primary key or insert duplicates if no uniqueness constraint exists.

## Terraform project layout

Illustrative structure (adapt to your actual filenames):

```text
aws-terraform/
  provider.tf
  vpc.tf
  subnets.tf
  routes.tf
  security_groups.tf
  dynamodb.tf
  rds.tf
  iam.tf
  s3.tf
  vpc_endpoints.tf
  glue_connection.tf
  glue_job.tf
  glue_job.py
  outputs.tf
  README.md
  .gitignore
```

The deployed Glue job points to an existing S3 script:

```hcl
resource "aws_glue_job" "dynamodb_to_postgres" {
  name              = "dynamodb-to-postgres-etl"
  role_arn          = aws_iam_role.glue_role.arn
  glue_version      = "5.0"
  worker_type       = "G.1X"
  number_of_workers = 2
  timeout           = 10

  connections = [aws_glue_connection.postgres_connection.name]

  command {
    name            = "glueetl"
    python_version  = "3"
    script_location = "s3://${aws_s3_bucket.glue_bucket.bucket}/scripts/glue_job.py"
  }

  default_arguments = {
    "--job-language"                    = "python"
    "--SECRET_ARN"                      = aws_db_instance.postgres.master_user_secret[0].secret_arn
    "--enable-continuous-cloudwatch-log" = "true"
  }
}
```

This configuration references an **already uploaded** S3 object. If your repository also defines `aws_s3_object.glue_script`, use that resource consistently instead, and ensure the local script matches the deployed S3 object. Do not define duplicate resources for the same object.

## Deploy and run

### Prerequisites

- AWS CLI and Terraform configured with an authorized profile (examples use `terraform-user`).
- Existing Terraform state tracking deployed infrastructure. Back up local state securely.
- RDS instance status **available** before executing the job.
- S3 script present at `scripts/glue_job.py`.
- Glue role can scan DynamoDB, read the script, retrieve the secret, and access required VPC/network resources.

### Terraform checks (PowerShell)

```powershell
cd C:\aws-terraform
terraform fmt
terraform validate
terraform plan
```

Review the plan before `terraform apply`, especially if it proposes recreating an existing VPC, database, or Lambda. The project previously recovered an empty local state from a valid backup. Never apply an unexpected mass-creation plan against existing infrastructure.

### Inspect Glue configuration

```powershell
aws glue get-job `
  --job-name dynamodb-to-postgres-etl `
  --query "Job.{Name:Name,Script:Command.ScriptLocation,Connections:Connections.Connections,GlueVersion:GlueVersion}" `
  --profile terraform-user `
  --region ap-southeast-2
```

### Run Glue manually

```powershell
aws glue start-job-run `
  --job-name dynamodb-to-postgres-etl `
  --profile terraform-user `
  --region ap-southeast-2
```

Use the returned run ID:

```powershell
aws glue get-job-run `
  --job-name dynamodb-to-postgres-etl `
  --run-id YOUR_JOB_RUN_ID `
  --query "JobRun.{State:JobRunState,Error:ErrorMessage,ExecutionTime:ExecutionTime}" `
  --profile terraform-user `
  --region ap-southeast-2
```

## Verify data in PostgreSQL

From an AWS CloudShell environment **with network access to the private RDS instance** (or another authorized host):

```bash
psql -h YOUR_PRIVATE_RDS_HOSTNAME -p 5432 -U postgres -d employeedb
```

Enter the database password at the prompt; do not store it in this README.

```sql
SELECT employee_id, name, department, salary
FROM employees
ORDER BY employee_id;

SELECT COUNT(*) FROM employees;

SELECT employee_id, COUNT(*)
FROM employees
GROUP BY employee_id
HAVING COUNT(*) > 1;
```

### Verified result

After starting the previously stopped RDS instance and rerunning the Glue job, the job **succeeded**. A PostgreSQL query returned **six rows**, including the two newly loaded employee IDs `E0001` and `E0002`:

| employee_id | name | department | salary |
|---|---|---|---:|
| E002 | Ram | Devops | 70000.00 |
| E001 | Ravi | IT | 50000.00 |
| E003 | Ramanujam | Devops-v | 3000.00 |
| E004 | Sam | IT-v2 | 70000.00 |
| **E0002** | **Ramanujam** | **Devops-v** | **3000.00** |
| **E0001** | **Sam** | **IT-v2** | **70000.00** |

The first four rows were already present; the last two demonstrate the successful Glue load. This confirms the **end-to-end batch transfer** for the tested records, not automatic ongoing synchronization.

## Troubleshooting

| Problem | Cause / resolution |
|---|---|
| `PSQLException: The connection attempt failed` | In the test, RDS had been stopped to reduce cost. Starting RDS and rerunning Glue resolved the failure. Also check VPC routing and TCP 5432 security-group access. |
| Glue job creation `AccessDeniedException` | AWS account restriction originally blocked job creation; AWS Support resolved it. |
| Terraform unexpectedly plans 35 creations | Local state was empty. A matching older state backup contained 32 resources; verify state and imports before applying. |
| Primary-key conflict or duplicate records | Current JDBC writer uses append. Use idempotent upsert/staging logic for repeatable production runs. |
| Secrets retrieval fails | Check `--SECRET_ARN`, IAM permission, Secrets Manager endpoint, DNS, and HTTPS connectivity. |
| DynamoDB scan fails | Check IAM `Scan`/`DescribeTable`, region, endpoint routes, and throughput. |
| Glue run succeeds but rows missing | Check job logs, table name, database name, SQL query, and whether the job processed an empty source. |

## Security and cost notes

- Keep RDS in private subnets. Allow inbound TCP 5432 only from the Glue security group and approved administration paths.
- Store credentials in AWS Secrets Manager, not in the README or source code.
- Protect Terraform state, which can contain sensitive data. Exclude `*.tfstate`, `*.tfstate.*`, `*.tfvars`, `.terraform/`, and `README.private.md` from public Git commits.
- Glue compute and RDS uptime incur charges. Stop RDS when not needed for this learning project, but **start it before a Glue run** and wait until its status is `available`.
- Avoid unnecessary Glue reruns while using append mode; they can add duplicate rows or fail on uniqueness constraints.
- For production, consider incremental loading, retry/error handling, JDBC batching, an idempotent upsert strategy, monitoring/alarms, and scheduled orchestration.

## Implementation history

1. Provisioned DynamoDB, VPC, private subnets, endpoints, security groups, IAM, S3, RDS, and Glue JDBC connection with Terraform.
2. AWS Glue job creation was initially blocked by an account restriction. A Lambda-based transfer was implemented and verified as an alternative.
3. AWS Support resolved the Glue restriction. Created `dynamodb-to-postgres-etl` with Terraform and configured the S3 PySpark script and JDBC connection.
4. Restored Terraform tracking after discovering an empty state file; reconciled existing resources rather than recreating them.
5. Initial Glue execution failed to connect to PostgreSQL because RDS was stopped.
6. Started RDS, reran Glue successfully, and verified `E0001` and `E0002` in PostgreSQL.

**Outcome:** AWS Glue batch ETL from DynamoDB to PostgreSQL RDS is working for the tested records.
