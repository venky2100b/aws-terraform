resource "aws_dynamodb_table" "employees" {
  name         = "employees"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "employee_id"

  attribute {
    name = "employee_id"
    type = "S"
  }

  tags = {
    Name        = "employees"
    Environment = "dev"
    Project     = "dynamo-to-postgres"
  }
}