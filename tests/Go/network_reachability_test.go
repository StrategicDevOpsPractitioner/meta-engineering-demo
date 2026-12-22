// Empirical feedback sensor: network reachability smoke tests.
//
// Runs after `terraform apply` to staging, from the same job, so Terraform is
// already initialised in ../../terraform and the AWS credentials are in the
// environment. It reads the Terraform outputs and checks the live AWS
// configuration (not the Terraform code) for two rules:
//
//  1. The web subnet can reach the database subnet: the database security
//     group admits the database port from the web security group, the web
//     group may send to it, and both tiers share a VPC whose local route
//     connects them.
//  2. The database subnet cannot reach the internet: its route table has no
//     route to an internet gateway, NAT gateway or other egress target, and
//     the database security group has no egress rules.
//
// These are configuration-level checks. They prove the network is set up to
// allow and deny the right paths without starting any EC2 instances.
package smoke

import (
	"context"
	"os"
	"strconv"
	"testing"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/ec2"
	ec2types "github.com/aws/aws-sdk-go-v2/service/ec2/types"
	"github.com/gruntwork-io/terratest/modules/terraform"
	"github.com/stretchr/testify/require"
)

type networkOutputs struct {
	vpcID            string
	publicSubnetIDs  []string
	privateSubnetIDs []string
	webSGID          string
	dbSGID           string
	dbPort           int32
	privateRouteTbl  string
}

func terraformDir() string {
	if dir := os.Getenv("TF_DIR"); dir != "" {
		return dir
	}
	return "../../terraform"
}

func readOutputs(t *testing.T) networkOutputs {
	t.Helper()
	opts := &terraform.Options{TerraformDir: terraformDir(), NoColor: true}

	port, err := strconv.Atoi(terraform.Output(t, opts, "db_port"))
	require.NoError(t, err, "db_port output is not a number")

	return networkOutputs{
		vpcID:            terraform.Output(t, opts, "vpc_id"),
		publicSubnetIDs:  terraform.OutputList(t, opts, "public_subnet_ids"),
		privateSubnetIDs: terraform.OutputList(t, opts, "private_subnet_ids"),
		webSGID:          terraform.Output(t, opts, "web_security_group_id"),
		dbSGID:           terraform.Output(t, opts, "db_security_group_id"),
		dbPort:           int32(port),
		privateRouteTbl:  terraform.Output(t, opts, "private_route_table_id"),
	}
}

func ec2Client(t *testing.T) *ec2.Client {
	t.Helper()
	cfg, err := config.LoadDefaultConfig(context.Background())
	require.NoError(t, err, "could not load AWS credentials")
	return ec2.NewFromConfig(cfg)
}

func sgRules(t *testing.T, client *ec2.Client, groupID string) []ec2types.SecurityGroupRule {
	t.Helper()
	var rules []ec2types.SecurityGroupRule
	pager := ec2.NewDescribeSecurityGroupRulesPaginator(client, &ec2.DescribeSecurityGroupRulesInput{
		Filters: []ec2types.Filter{{Name: aws.String("group-id"), Values: []string{groupID}}},
	})
	for pager.HasMorePages() {
		page, err := pager.NextPage(context.Background())
		require.NoError(t, err)
		rules = append(rules, page.SecurityGroupRules...)
	}
	return rules
}

// coversPort reports whether a rule allows TCP traffic on port.
func coversPort(rule ec2types.SecurityGroupRule, port int32) bool {
	proto := aws.ToString(rule.IpProtocol)
	if proto == "-1" {
		return true
	}
	return proto == "tcp" && aws.ToInt32(rule.FromPort) <= port && port <= aws.ToInt32(rule.ToPort)
}

func referencesGroup(rule ec2types.SecurityGroupRule, groupID string) bool {
	return rule.ReferencedGroupInfo != nil && aws.ToString(rule.ReferencedGroupInfo.GroupId) == groupID
}

func TestWebSubnetCanReachDatabaseSubnet(t *testing.T) {
	t.Parallel()
	out := readOutputs(t)
	client := ec2Client(t)

	// Both tiers must be in the same VPC, so the VPC's local route connects them.
	subnets, err := client.DescribeSubnets(context.Background(), &ec2.DescribeSubnetsInput{
		SubnetIds: append(append([]string{}, out.publicSubnetIDs...), out.privateSubnetIDs...),
	})
	require.NoError(t, err)
	require.Len(t, subnets.Subnets, len(out.publicSubnetIDs)+len(out.privateSubnetIDs))
	for _, s := range subnets.Subnets {
		require.Equal(t, out.vpcID, aws.ToString(s.VpcId), "subnet %s is not in the VPC", aws.ToString(s.SubnetId))
	}

	// Database security group admits the database port from the web security group.
	dbIngressFromWeb := false
	for _, r := range sgRules(t, client, out.dbSGID) {
		if !aws.ToBool(r.IsEgress) && referencesGroup(r, out.webSGID) && coversPort(r, out.dbPort) {
			dbIngressFromWeb = true
		}
	}
	require.True(t, dbIngressFromWeb, "database security group does not admit port %d from the web tier", out.dbPort)

	// Web security group is allowed to send to the database tier on that port.
	webEgressToDB := false
	for _, r := range sgRules(t, client, out.webSGID) {
		if aws.ToBool(r.IsEgress) && coversPort(r, out.dbPort) &&
			(referencesGroup(r, out.dbSGID) || aws.ToString(r.CidrIpv4) == "0.0.0.0/0") {
			webEgressToDB = true
		}
	}
	require.True(t, webEgressToDB, "web security group cannot send to the database tier on port %d", out.dbPort)
}

func TestDatabaseSubnetCannotReachInternet(t *testing.T) {
	t.Parallel()
	out := readOutputs(t)
	client := ec2Client(t)

	// Every private subnet must use a route table whose only routes are local.
	tables, err := client.DescribeRouteTables(context.Background(), &ec2.DescribeRouteTablesInput{
		Filters: []ec2types.Filter{{Name: aws.String("association.subnet-id"), Values: out.privateSubnetIDs}},
	})
	require.NoError(t, err)
	require.NotEmpty(t, tables.RouteTables, "private subnets have no explicit route table association")

	for _, rt := range tables.RouteTables {
		for _, route := range rt.Routes {
			target := aws.ToString(route.GatewayId)
			if target == "local" {
				continue
			}
			t.Errorf("route table %s gives the database tier a non-local route: destination %s via gateway=%q nat=%q tgw=%q peering=%q eni=%q egress-only=%q",
				aws.ToString(rt.RouteTableId),
				firstNonEmpty(aws.ToString(route.DestinationCidrBlock), aws.ToString(route.DestinationIpv6CidrBlock), aws.ToString(route.DestinationPrefixListId)),
				target,
				aws.ToString(route.NatGatewayId),
				aws.ToString(route.TransitGatewayId),
				aws.ToString(route.VpcPeeringConnectionId),
				aws.ToString(route.NetworkInterfaceId),
				aws.ToString(route.EgressOnlyInternetGatewayId),
			)
		}
	}

	// The database security group must have no egress rules at all.
	for _, r := range sgRules(t, client, out.dbSGID) {
		if aws.ToBool(r.IsEgress) {
			t.Errorf("database security group has an egress rule %s (protocol %s, cidr %q)",
				aws.ToString(r.SecurityGroupRuleId), aws.ToString(r.IpProtocol), aws.ToString(r.CidrIpv4))
		}
	}
}

func firstNonEmpty(values ...string) string {
	for _, v := range values {
		if v != "" {
			return v
		}
	}
	return ""
}

// TestSimulatedPolicyViolation lets you rehearse the "real failure" path of
// workflow 3 (escalation and the Smoke Test Gate) without weakening the network.
// It is skipped unless SMOKE_SIMULATE_POLICY_VIOLATION=1, which the workflow
// only sets when you run it by hand with simulate_smoke_failure=policy-violation.
func TestSimulatedPolicyViolation(t *testing.T) {
	if os.Getenv("SMOKE_SIMULATE_POLICY_VIOLATION") != "1" {
		t.Skip("set SMOKE_SIMULATE_POLICY_VIOLATION=1 to rehearse a policy-violation failure")
	}
	t.Fatal("SIMULATED POLICY VIOLATION: the database subnet must not be reachable from the internet, " +
		"but this rehearsal reports that it is. No real resource was changed; this failure exists to " +
		"exercise the escalation path and the Smoke Test Gate.")
}
