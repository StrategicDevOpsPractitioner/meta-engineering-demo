# Production: larger CIDRs, three availability zones.
environment          = "prod"
vpc_cidr             = "10.10.0.0/16"
public_subnet_cidrs  = ["10.10.0.0/22", "10.10.4.0/22", "10.10.8.0/22"]
private_subnet_cidrs = ["10.10.64.0/22", "10.10.68.0/22", "10.10.72.0/22"]

flow_log_retention_days = 365
