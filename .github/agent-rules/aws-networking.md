# Feed-forward rules: AWS networking (Terraform Coder Agent)

These rules tell the Terraform Coder Agent how our network must be built.
The agent reads them before writing any Terraform. The computational sensors
(`terraform fmt`, `terraform validate`, TFLint, Checkov) and the Security
Agent check the result afterwards.

## NET-1 Subnet segmentation
- The web tier lives only in public subnets (`aws_subnet.public`, tag `Tier = "web"`).
- The database tier lives only in private subnets (`aws_subnet.private`, tag `Tier = "db"`).
- New workloads get their own subnets and their own route table. Never put two tiers in one subnet.
- One subnet per availability zone per tier. Use `data.aws_availability_zones.available` for zone names.
- Subnet CIDRs come from `environments/<env>.tfvars`, never hard-coded in `.tf` files, and must not overlap.
- `map_public_ip_on_launch` is always `false`.

## NET-2 Ingress and egress
- Private (database or cache) subnets have NO route to the internet: no internet gateway route, no NAT gateway, no egress-only gateway.
- Security groups allow only what a rule below names. No `0.0.0.0/0` ingress except HTTPS (443) to the web tier.
- Database and cache security groups accept traffic only from another security group (`referenced_security_group_id`), never from a CIDR.
- Database and cache security groups have no egress rules.
- Never open SSH (22) or RDP (3389). Use SSM Session Manager instead.
- Write rules as `aws_vpc_security_group_ingress_rule` / `aws_vpc_security_group_egress_rule` resources, each with a `description`.

## NET-3 Naming convention
- Every `Name` tag is `${local.name_prefix}-<purpose>[-<index>]`, for example `sdp-harness-staging-private-db-1`.
- Terraform resource names are snake_case and describe the purpose (`redis`, not `sg2`).
- Variables have a `description` and a `type`.

## NET-4 Tagging convention
- Do not add `Project`, `Environment`, `ManagedBy` or `Repository` tags by hand; the provider's `default_tags` sets them.
- Every subnet, route table and security group has a `Tier` tag (`web`, `db`, `cache`, ...).

## NET-5 Working practice
- Keep each change as small as the request allows. Do not refactor unrelated code.
- Add an output for every new ID the smoke tests or other stacks will need.
- If a request conflicts with these rules, implement the closest compliant design and explain the conflict in a comment at the top of the changed file.
