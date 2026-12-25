resource "aws_lambda_function" "dynamodb_to_postgres" {
  function_name = "dynamodb-to-postgres-lambda"

  role    = aws_iam_role.lambda_role.arn
  handler = "lambda_function.lambda_handler"
  runtime = "python3.12"

  filename         = "${path.module}/lambda_function.zip"
  source_code_hash = filebase64sha256("${path.module}/lambda_function.zip")

  timeout     = 60
  memory_size = 256

  vpc_config {
    subnet_ids = [
      aws_subnet.private_subnet_1.id,
      aws_subnet.private_subnet_2.id
    ]

    security_group_ids = [
      aws_security_group.glue_sg.id
    ]
  }

  environment {
    variables = {
      DYNAMODB_TABLE = aws_dynamodb_table.employees.name

      SECRET_ARN = aws_db_instance.postgres.master_user_secret[0].secret_arn

      DB_HOST = aws_db_instance.postgres.address

      DB_NAME = aws_db_instance.postgres.db_name
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.lambda_basic,
    aws_iam_role_policy_attachment.lambda_vpc,
    aws_iam_role_policy.lambda_dynamodb,
    aws_iam_role_policy.lambda_secrets,
    aws_vpc_endpoint.dynamodb,
    aws_vpc_endpoint.secretsmanager
  ]

  tags = {
    Name    = "dynamodb-to-postgres-lambda"
    Project = "dynamodb-to-postgres"
  }
}