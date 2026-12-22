# Web and database security groups.
#
# Rules (see .github/agent-rules/aws-networking.md):
#   - Web tier accepts HTTPS from var.web_ingress_cidrs.
#   - Database tier accepts var.db_port ONLY from the web security group.
#   - Database tier has no egress rules at all.

resource "aws_security_group" "web" {
  # checkov:skip=CKV2_AWS_5:Attached to web servers or load balancers by the application stack, not by this network module
  name        = "${local.name_prefix}-web-sg"
  description = "Web tier: HTTPS in, HTTPS and database out"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-web-sg"
    Tier = "web"
  }
}

resource "aws_security_group" "db" {
  # checkov:skip=CKV2_AWS_5:Attached to database instances by the application stack, not by this network module
  name        = "${local.name_prefix}-db-sg"
  description = "Database tier: reachable only from the web tier, no egress"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-db-sg"
    Tier = "db"
  }
}

# ---------- Web tier rules ----------

resource "aws_vpc_security_group_ingress_rule" "web_https" {
  for_each = toset(var.web_ingress_cidrs)

  security_group_id = aws_security_group.web.id
  description       = "HTTPS from ${each.value}"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = each.value
}

resource "aws_vpc_security_group_egress_rule" "web_to_db" {
  security_group_id            = aws_security_group.web.id
  description                  = "Web tier to database tier"
  ip_protocol                  = "tcp"
  from_port                    = var.db_port
  to_port                      = var.db_port
  referenced_security_group_id = aws_security_group.db.id
}

resource "aws_vpc_security_group_egress_rule" "web_https_out" {
  security_group_id = aws_security_group.web.id
  description       = "HTTPS out for package updates and external APIs"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

# ---------- Database tier rules ----------

resource "aws_vpc_security_group_ingress_rule" "db_from_web" {
  security_group_id            = aws_security_group.db.id
  description                  = "Database port from the web tier only"
  ip_protocol                  = "tcp"
  from_port                    = var.db_port
  to_port                      = var.db_port
  referenced_security_group_id = aws_security_group.web.id
}

# No egress rules for the database tier: Terraform removes AWS's default
# allow-all egress rule from security groups it manages.
