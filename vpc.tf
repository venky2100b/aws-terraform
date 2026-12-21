resource "aws_vpc" "pipeline_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "data-pipeline-vpc"
    Environment = "dev"
    Project     = "dynamodb-to-postgres"
  }
}