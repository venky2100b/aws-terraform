# -----------------------------------
# AWS Glue Security Group
# -----------------------------------
resource "aws_security_group" "glue_sg" {
  name        = "pipeline-glue-sg"
  description = "Security group for AWS Glue"
  vpc_id      = aws_vpc.pipeline_vpc.id

  tags = {
    Name = "pipeline-glue-sg"
  }
}

# Glue workers communicate with each other
resource "aws_vpc_security_group_ingress_rule" "glue_self" {
  security_group_id            = aws_security_group.glue_sg.id
  referenced_security_group_id = aws_security_group.glue_sg.id

  ip_protocol = "tcp"
  from_port   = 0
  to_port     = 65535

  description = "Allow Glue worker communication"
}

# Allow Glue outbound traffic
resource "aws_vpc_security_group_egress_rule" "glue_outbound" {
  security_group_id = aws_security_group.glue_sg.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"

  description = "Allow Glue outbound traffic"
}

# -----------------------------------
# PostgreSQL Security Group
# -----------------------------------

resource "aws_security_group" "postgres_sg" {
  name        = "pipeline-postgres-sg"
  description = "Security group for PostgreSQL RDS"
  vpc_id      = aws_vpc.pipeline_vpc.id
  tags = {
    Name = "pipeline-postgres-sg"
  }
}

# Allow PostgresgL access ONLY from Glue
resource "aws_vpc_security_group_ingress_rule" "postgres_from_glue" {
  security_group_id            = aws_security_group.postgres_sg.id
  referenced_security_group_id = aws_security_group.glue_sg.id

  ip_protocol = "tcp"
  from_port   = 5432
  to_port     = 5432

  description = "Allow PostgreSQL access from Glue"
}