resource "aws_glue_job" "dynamodb_to_postgres" {
  name     = "dynamodb-to-postgres-etl"
  role_arn = aws_iam_role.glue_role.arn

  glue_version      = "5.0"
  worker_type       = "G.1X"
  number_of_workers = 2
  timeout           = 10

  connections = [
    aws_glue_connection.postgres_connection.name
  ]

  command {
    name           = "glueetl"
    python_version = "3"

    script_location = "s3://${aws_s3_bucket.glue_bucket.bucket}/scripts/glue_job.py"
  }

  default_arguments = {
    "--job-language" = "python"

    "--SECRET_ARN" = aws_db_instance.postgres.master_user_secret[0].secret_arn

    "--enable-continuous-cloudwatch-log" = "true"
  }

  depends_on = [
    aws_iam_role_policy.glue_dynamodb_policy,
    aws_iam_role_policy.glue_secrets_policy,
    aws_iam_role_policy.glue_s3_policy
  ]
}