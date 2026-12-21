resource "aws_glue_connection" "postgres_connection" {
  name            = "pipeline-postgres-connection"
  connection_type = "JDBC"

  connection_properties = {
    JDBC_CONNECTION_URL = "jdbc:postgresql://${aws_db_instance.postgres.endpoint}/${aws_db_instance.postgres.db_name}"

    SECRET_ID = aws_db_instance.postgres.master_user_secret[0].secret_arn
  }

  physical_connection_requirements {
    availability_zone = aws_subnet.private_subnet_1.availability_zone

    security_group_id_list = [
      aws_security_group.glue_sg.id
    ]

    subnet_id = aws_subnet.private_subnet_1.id
  }

  tags = {
    Name    = "pipeline-postgres-connection"
    Project = "dynamodb-to-postgres"
  }
}