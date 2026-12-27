# RDS DB Subnet Group
resource "aws_db_subnet_group" "postgres_subnet_group" {
  name = "pipeline-postgres-subnet-group"

  subnet_ids = [
    aws_subnet.private_subnet_1.id,
    aws_subnet.private_subnet_2.id
  ]

  tags = {
    Name = "pipeline-postgres-subnet-group"
  }
}
# PostgreSQL RDS Instance
resource "aws_db_instance" "postgres" {
  identifier        = "pipeline-postgres-db"
  engine            = "postgres"
  instance_class    = "db.t3.micro"
  allocated_storage = 20
  storage_type      = "gp3"

  db_name  = "employeedb"
  username = "postgres"

  manage_master_user_password = true
  db_subnet_group_name        = aws_db_subnet_group.postgres_subnet_group.name
  vpc_security_group_ids = [
    aws_security_group.postgres_sg.id
  ]

  publicly_accessible     = false
  multi_az                = false
  backup_retention_period = 0
  deletion_protection     = false
  skip_final_snapshot     = true

  tags = {
    Name        = "pipeline-postgres-db"
    Environment = "dev"
  }
}
