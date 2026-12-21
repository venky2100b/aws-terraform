# S3 Gateway Endpoint
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.pipeline_vpc.id
  service_name      = "com.amazonaws.ap-southeast-2.s3"
  vpc_endpoint_type = "Gateway"

  route_table_ids = [
    aws_route_table.private_rt.id
  ]

  tags = {
    Name = "pipeline-s3-endpoint"
  }
}

# DynamoDB Gateway Endpoint
resource "aws_vpc_endpoint" "dynamodb" {
  vpc_id            = aws_vpc.pipeline_vpc.id
  service_name      = "com.amazonaws.ap-southeast-2.dynamodb"
  vpc_endpoint_type = "Gateway"

  route_table_ids = [
    aws_route_table.private_rt.id
  ]

  tags = {
    Name = "pipeline-dynamodb-endpoint"
  }
}

# Security Group for Secrets Manager Endpoint
resource "aws_security_group" "secrets_endpoint_sg" {
  name        = "pipeline-secrets-endpoint-sg"
  description = "Allow Glue to access Secrets Manager endpoint"
  vpc_id      = aws_vpc.pipeline_vpc.id

  tags = {
    Name = "pipeline-secrets-endpoint-sg"
  }
}

# Allow HTTPS from Glue
resource "aws_vpc_security_group_ingress_rule" "secrets_https" {
  security_group_id            = aws_security_group.secrets_endpoint_sg.id
  referenced_security_group_id = aws_security_group.glue_sg.id

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  description = "Allow HTTPS from Glue"
}

# Secrets Manager Interface Endpoint
resource "aws_vpc_endpoint" "secretsmanager" {
  vpc_id              = aws_vpc.pipeline_vpc.id
  service_name        = "com.amazonaws.ap-southeast-2.secretsmanager"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true

  subnet_ids = [
    aws_subnet.private_subnet_1.id,
    aws_subnet.private_subnet_2.id
  ]

  security_group_ids = [
    aws_security_group.secrets_endpoint_sg.id
  ]

  tags = {
    Name = "pipeline-secretsmanager-endpoint"
  }
}