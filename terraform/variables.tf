# Environment input parameters. Values per environment live in
# environments/<env>.tfvars.

variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "availability_zone_suffixes" {
  description = "Zone letters to use in aws_region, in order (for example [\"a\", \"b\", \"c\"]). Must cover at least as many zones as there are subnets."
  type        = list(string)
  default     = ["a", "b", "c"]
}

variable "project_name" {
  description = "Short name used as a prefix for every resource name."
  type        = string
  default     = "sdp-harness"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,24}$", var.project_name))
    error_message = "project_name must be 3-24 characters of lower-case letters, digits and hyphens."
  }
}

variable "environment" {
  description = "Environment name, for example staging or prod."
  type        = string

  validation {
    condition     = contains(["staging", "prod"], var.environment)
    error_message = "environment must be staging or prod."
  }
}

variable "repository" {
  description = "Repository that manages this infrastructure (used as a tag)."
  type        = string
  default     = "unknown"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for the public (web tier) subnets, one per availability zone."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for the private (database tier) subnets, one per availability zone."
  type        = list(string)
}

variable "web_ingress_cidrs" {
  description = "CIDR blocks allowed to reach the web tier on HTTPS."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "db_port" {
  description = "TCP port the database listens on."
  type        = number
  default     = 5432
}

variable "flow_log_retention_days" {
  description = "How long to keep VPC flow logs in CloudWatch."
  type        = number
  default     = 365
}

variable "extra_tags" {
  description = "Additional tags applied to every resource."
  type        = map(string)
  default     = {}
}
