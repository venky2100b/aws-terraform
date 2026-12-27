output "vpc_id" {
  description = "ID of the pipeline VPC"
  value       = aws_vpc.pipeline_vpc.id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.pipeline_vpc.cidr_block
}

output "private_subnet_1_id" {
  description = "First private subnet ID"
  value       = aws_subnet.private_subnet_1.id
}

output "private_subnet_2_id" {
  description = "Second private subnet ID"
  value       = aws_subnet.private_subnet_2.id
}

output "private_route_table_id" {
  description = "Private route table ID"
  value       = aws_route_table.private_rt.id
}

output "glue_security_group_id" {
  description = "AWS Glue security group ID"
  value       = aws_security_group.glue_sg.id
}

output "postgres_security_group_id" {
  description = "PostgreSQL security group ID"
  value       = aws_security_group.postgres_sg.id
}

output "dynamodb_table_name" {
  value = aws_dynamodb_table.employees.name
}

output "dynamodb_table_arn" {
  value = aws_dynamodb_table.employees.arn
}

output "postgres_endpoint" {
  value = aws_db_instance.postgres.endpoint
}

output "postgres_database" {
  value = aws_db_instance.postgres.db_name
}

output "postgres_secret_arn" {
  value = aws_db_instance.postgres.master_user_secret[0].secret_arn
}

output "glue_role_arn" {
  description = "IAM role ARN for AWS Glue"
  value       = aws_iam_role.glue_role.arn
}

output "glue_s3_bucket_name" {
  value = aws_s3_bucket.glue_bucket.bucket
}

output "s3_endpoint_id" {
  value = aws_vpc_endpoint.s3.id
}

output "dynamodb_endpoint_id" {
  value = aws_vpc_endpoint.dynamodb.id
}

output "secretsmanager_endpoint_id" {
  value = aws_vpc_endpoint.secretsmanager.id
}

output "glue_connection_name" {
  description = "PostgreSQL JDBC connection name"
  value       = aws_glue_connection.postgres_connection.name
}

output "lambda_function_name" {
  description = "DynamoDB to PostgreSQL Lambda function"
  value       = aws_lambda_function.dynamodb_to_postgres.function_name
}

output "lambda_function_arn" {
  description = "Lambda function ARN"
  value       = aws_lambda_function.dynamodb_to_postgres.arn
}

output "glue_etl_job" {
  description = "Glue Job Name"
  value       = aws_glue_job.dynamodb_to_postgres.name
}

output "glue_job_arn" {
  description = "Glue Job ARN"
  value       = aws_glue_job.dynamodb_to_postgres.arn
}