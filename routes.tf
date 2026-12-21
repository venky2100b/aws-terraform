# Private Route Table
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.pipeline_vpc.id

  tags = {
    Name = "pipeline-private-route-table"
  }
}

# Associate Private Subnet 1
resource "aws_route_table_association" "private_subnet_1_assoc" {
  subnet_id      = aws_subnet.private_subnet_1.id
  route_table_id = aws_route_table.private_rt.id
}

# Associate private Subnet 2
resource "aws_route_table_association" "private_subnet_2_assoc" {
  subnet_id      = aws_subnet.private_subnet_2.id
  route_table_id = aws_route_table.private_rt.id
}