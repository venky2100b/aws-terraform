# IAM Role for AWS Glue
resource "aws_iam_role" "glue_role" {
  name = "pipeline-glue-service-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "glue.amazonaws.com"
        }

        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name    = "pipeline-glue-service-role"
    Project = "dynamodb-to-postgres"
  }
}

# Attach AWS managed Glue service policy
resource "aws_iam_role_policy_attachment" "glue_service_policy" {
  role       = aws_iam_role.glue_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole"
}

# Allow Glue to read DynamoDB employees table
resource "aws_iam_role_policy" "glue_dynamodb_policy" {
  name = "pipeline-glue-dynamodb-read"
  role = aws_iam_role.glue_role.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "dynamodb:DescribeTable",
          "dynamodb:Scan"
        ]

        Resource = aws_dynamodb_table.employees.arn
      }
    ]
  })
}

# Allow Glue to retrieve PostgreSQL credentials
resource "aws_iam_role_policy" "glue_secrets_policy" {
  name = "pipeline-glue-postgres-secrets"
  role = aws_iam_role.glue_role.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]

        Resource = aws_db_instance.postgres.master_user_secret[0].secret_arn
      }
    ]
  })
}
resource "aws_iam_role_policy" "glue_s3_policy" {
  name = "pipeline-glue-s3-access"
  role = aws_iam_role.glue_role.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]

        Resource = aws_s3_bucket.glue_bucket.arn
      },
      {
        Effect = "Allow"

        Action = [
          "s3:GetObject",
          "s3:PutObject"
        ]

        Resource = "${aws_s3_bucket.glue_bucket.arn}/*"
      }
    ]
  })
}