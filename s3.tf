resource "aws_s3_bucket" "glue_bucket" {
  bucket_prefix = "pipeline-glue-assets-"

  force_destroy = false

  tags = {
    Name    = "pipeline-glue-assets"
    Project = "dynamodb-to-postgres"
  }
}

resource "aws_s3_bucket_public_access_block" "glue_bucket" {
  bucket = aws_s3_bucket.glue_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}