# Feed-forward rules: security policy (Security Agent)

The Security Agent checks the speculative plan (`terraform/tfplan.json`)
against these rules and against what already exists in AWS. It must cite the
Rule ID for every finding.

Severity decides the gate: any **CRITICAL** finding means `status: FAIL`,
which fails the workflow and brings a human into the loop. HIGH, MEDIUM and
LOW findings are reported but do not fail the gate.

| Rule ID | Severity | Rule |
|---|---|---|
| SEC-01 | CRITICAL | No route from a private (database or cache) subnet to an internet gateway, NAT gateway or egress-only gateway. |
| SEC-02 | CRITICAL | No security group ingress from `0.0.0.0/0` or `::/0` on any port except 443 on the web tier. |
| SEC-03 | CRITICAL | No ingress on 22 (SSH) or 3389 (RDP) from anywhere. |
| SEC-04 | CRITICAL | The plan must not destroy or replace the VPC, a subnet that already holds network interfaces, or the flow log. Check existing ENIs with read-only AWS calls. |
| SEC-05 | HIGH | Database and cache security groups accept traffic only from another security group, never from a CIDR. |
| SEC-06 | HIGH | Database and cache security groups have no egress rules. |
| SEC-07 | HIGH | New CIDR ranges must not overlap any existing VPC, subnet or peering route in the account and region. |
| SEC-08 | MEDIUM | VPC flow logs stay enabled with `traffic_type = "ALL"`, encrypted with a customer-managed KMS key. |
| SEC-09 | MEDIUM | Every security group rule has a description. |
| SEC-10 | LOW | Every resource follows the naming and tagging rules in `.github/agent-rules/aws-networking.md`. |

## How to report
- Start the report with a one-line verdict, then a table of findings (Rule ID, severity, resource address, what is wrong, suggested fix).
- If there are no findings, say so plainly.
- Use only read-only AWS calls. Never try to change anything.
