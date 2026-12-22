# Staging: smaller CIDRs, two availability zones.
environment          = "staging"
vpc_cidr             = "10.20.0.0/20"
public_subnet_cidrs  = ["10.20.0.0/24", "10.20.1.0/24"]
private_subnet_cidrs = ["10.20.8.0/24", "10.20.9.0/24"]

flow_log_retention_days = 365

extra_tags = {
  Purpose = "smoke-test"
}
