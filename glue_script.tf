resource "aws_s3_object" "glue_script" {
  bucket = aws_s3_bucket.glue_bucket.id
  key    = "scripts/glue_job.py"

  source = "${path.module}/glue_job.py"
  etag   = filemd5("${path.module}/glue_job.py")
}