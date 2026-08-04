/**
 * Data sources and locals only. Resources live in vpc.tf and rds.tf.
 */

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  # RDS requires a subnet group spanning at least two AZs, even for a
  # single-AZ instance.
  availability_zones = slice(data.aws_availability_zones.available.names, 0, 2)

  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Template    = "aws-rds-postgres"
    },
    var.tags,
  )
}
