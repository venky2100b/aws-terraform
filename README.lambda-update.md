# Pipeline update: AWS Lambda replaces AWS Glue

## Overview
This project moves employee records from **Amazon DynamoDB** to **Amazon RDS for PostgreSQL**, with infrastructure managed by **Terraform**.

The original design used AWS Glue Visual ETL. Creating the Glue job was blocked by an `AccessDeniedException` on the AWS account. The implementation was therefore changed to use **AWS Lambda** for the extraction and loading logic. Existing VPC, private subnets, security groups, DynamoDB table, and RDS database are reused.

## Updated architecture

```mermaid
flowchart LR
  D[(DynamoDB: employees)] -->|Read employee records| L[AWS Lambda: Python ETL]
  L -->|SQL INSERT / UPSERT| R[(Amazon RDS: PostgreSQL / employeedb)]
  T[Terraform] -.provisions.-> L
  T -.provisions.-> D
  T -.provisions.-> R
  S[AWS Secrets Manager / secure configuration] -.database credentials.-> L
  C[Amazon CloudWatch Logs] <-->|execution logs| L
```

> The diagram illustrates the intended integration. Confirm that the deployed Lambda code uses Secrets Manager before documenting that connection as implemented.

## What changed

| Component | Original approach | Updated approach |
|---|---|---|
| ETL service | AWS Glue Visual ETL | AWS Lambda with Python |
| Execution | Glue job | Lambda invocation |
| Deployment | Glue job definition and script | Terraform-managed Lambda function and ZIP package |
| Source | DynamoDB `employees` | Unchanged |
| Destination | RDS PostgreSQL `employeedb` | Unchanged |
| Networking | VPC/private subnets/security groups | Reuse existing resources; Lambda must have suitable VPC access |
| Permissions | Glue service role | Lambda execution role with DynamoDB, networking, logging and credential access as required |

## Processing flow

1. A Lambda invocation starts the Python handler.
2. The handler reads employee records from the DynamoDB `employees` table.
3. It maps fields such as `employee_id`, `name`, `department`, and `salary` to PostgreSQL columns.
4. It connects to the PostgreSQL database in RDS and inserts or updates records, depending on the implemented SQL.
5. It records execution results and errors in CloudWatch Logs.

**Invocation trigger:** Document whether the deployed function is invoked manually, by EventBridge, or by another trigger. Do not assume automatic synchronization until a trigger is configured.

## Deployment and verification

Use your configured AWS CLI profile and region (`terraform-user`, `ap-southeast-2`):

```powershell
terraform init
terraform validate
terraform plan
terraform apply

aws lambda list-functions --region ap-southeast-2 --profile terraform-user
```

To invoke the function, replace `YOUR_LAMBDA_FUNCTION_NAME` with the deployed function name:

```powershell
aws lambda invoke --function-name YOUR_LAMBDA_FUNCTION_NAME --payload '{}' --cli-binary-format raw-in-base64-out --region ap-southeast-2 --profile terraform-user response.json
Get-Content response.json
```

To verify the destination from a machine with network access to the private RDS instance:

```sql
SELECT employee_id, name, department, salary
FROM employees
ORDER BY employee_id;
```

The DynamoDB source was populated with two sample employee records. Verify both appear in PostgreSQL after a successful invocation. This verification should be recorded as complete only after checking the query results.

## Security and networking

- Keep the RDS instance private and allow PostgreSQL port **5432** only from the appropriate Lambda security group.
- If Lambda is VPC-attached, provide a route or VPC endpoint for DynamoDB and any other AWS APIs it calls.
- Give the Lambda execution role least-privilege access to DynamoDB, CloudWatch Logs, required VPC network-interface actions, and any secrets it reads.
- Keep database passwords out of Python source, Terraform variables committed to Git, and the public README.
- Never commit `.tfstate`, `.tfvars` containing secrets, `.env`, or `README.private.md`.
- Do not publish real AWS account IDs, RDS hostnames, secret ARNs, or other environment-specific identifiers unnecessarily.

## Troubleshooting

| Symptom | Check |
|---|---|
| Lambda times out | VPC routes, security groups, database reachability, and timeout setting |
| DynamoDB access denied | Execution-role permissions and DynamoDB endpoint connectivity |
| PostgreSQL connection fails | RDS endpoint, port 5432, database credentials, subnet routing and security groups |
| Missing Python module | Ensure dependencies are included in the deployment ZIP or a compatible Lambda layer |
| Duplicate rows on rerun | Use an appropriate primary key and `INSERT ... ON CONFLICT` if upsert behavior is required |
| No records in PostgreSQL | Check Lambda response and CloudWatch logs, then query the database directly |

## Project status (25 December 2026)

- Completed previously: Terraform-managed network resources, DynamoDB table with two sample records, RDS PostgreSQL database, IAM and endpoint setup.
- AWS Glue: job creation blocked by account access restrictions.
- AWS Lambda: manual creation was tested, then removed to restart with Terraform; a Lambda deployment ZIP was subsequently created.
- Verification: confirm the Terraform-deployed Lambda function, invocation outcome, and two destination records before marking the migration complete.

## Documentation maintenance

Keep this section in the **public `README.md`** and put any actual endpoint, resource ID, or operational secrets reference in the untracked **`README.private.md`**. Remove or archive Glue-specific job deployment instructions from the active setup path, but retain a short note explaining why the design changed.
