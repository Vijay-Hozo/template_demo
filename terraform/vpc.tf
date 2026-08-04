/**
 * A VPC with two private subnets for the database. No internet gateway and no
 * NAT: nothing here needs to reach the internet, and the database must not be
 * reachable from it.
 */

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, { Name = "${local.name_prefix}-vpc" })
}

resource "aws_subnet" "data" {
  count = length(var.data_subnet_cidrs)

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.data_subnet_cidrs[count.index]
  availability_zone = local.availability_zones[count.index]

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-data-${count.index + 1}"
    Tier = "data"
  })
}

resource "aws_db_subnet_group" "main" {
  name       = "${local.name_prefix}-db-subnets"
  subnet_ids = aws_subnet.data[*].id

  tags = merge(local.common_tags, { Name = "${local.name_prefix}-db-subnets" })
}

# ── Client access ────────────────────────────────────────────────────────────

# Attach this to whatever needs to reach the database — an app tier, a bastion,
# a Lambda. Membership in this group is what grants access, rather than a CIDR
# that has to be kept in sync.
resource "aws_security_group" "client" {
  name_prefix = "${local.name_prefix}-db-client-"
  description = "Attach to workloads that need to reach the database"
  vpc_id      = aws_vpc.main.id

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, { Name = "${local.name_prefix}-db-client-sg" })
}

resource "aws_vpc_security_group_egress_rule" "client_to_database" {
  security_group_id = aws_security_group.client.id
  description       = "PostgreSQL to the database"

  referenced_security_group_id = aws_security_group.database.id
  ip_protocol                  = "tcp"
  from_port                    = var.db_port
  to_port                      = var.db_port
}
