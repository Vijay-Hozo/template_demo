output "db_instance_identifier" {
  description = "RDS instance identifier."
  value       = aws_db_instance.postgres.identifier
}

output "db_endpoint" {
  description = "Connection endpoint in host:port form."
  value       = aws_db_instance.postgres.endpoint
}

output "db_address" {
  description = "Hostname of the database."
  value       = aws_db_instance.postgres.address
}

output "db_port" {
  description = "Port the database listens on."
  value       = aws_db_instance.postgres.port
}

output "db_name" {
  description = "Name of the initial database."
  value       = aws_db_instance.postgres.db_name
}

output "master_username" {
  description = "Master username."
  value       = aws_db_instance.postgres.username
}

output "master_user_secret_arn" {
  description = "ARN of the Secrets Manager secret RDS manages the master credentials in. Read the password from here."
  value       = aws_db_instance.postgres.master_user_secret[0].secret_arn
}

output "client_security_group_id" {
  description = "Attach this security group to anything that needs to reach the database."
  value       = aws_security_group.client.id
}

output "database_security_group_id" {
  description = "ID of the database's own security group."
  value       = aws_security_group.database.id
}

output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.main.id
}

output "db_subnet_group_name" {
  description = "Name of the DB subnet group."
  value       = aws_db_subnet_group.main.name
}
