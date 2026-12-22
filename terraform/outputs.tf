# Exported network IDs. The smoke tests in tests/Go read these.

output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of the public (web tier) subnets."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the private (database tier) subnets."
  value       = aws_subnet.private[*].id
}

output "web_security_group_id" {
  description = "ID of the web tier security group."
  value       = aws_security_group.web.id
}

output "db_security_group_id" {
  description = "ID of the database tier security group."
  value       = aws_security_group.db.id
}

output "db_port" {
  description = "TCP port the database tier accepts from the web tier."
  value       = var.db_port
}

output "private_route_table_id" {
  description = "ID of the route table used by the private (database) subnets."
  value       = aws_route_table.private.id
}
