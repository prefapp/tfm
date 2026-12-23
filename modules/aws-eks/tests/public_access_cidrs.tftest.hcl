# Tests for the public endpoint allowlist (cluster_endpoint_public_access_cidrs).
#
# They run offline with mocked providers and `command = plan`, so they need no AWS credentials.
#
# What they cover: the input validation and the warning check in checks_endpoint.tf.
# What they cannot cover: that the value reaches aws_eks_cluster.vpc_config.public_access_cidrs.
# That resource lives inside the upstream terraform-aws-modules/eks module, and a test can only
# read module outputs, which do not include the CIDR list. Verify it with a real plan instead.
#
# A check that fails is reported as a test failure unless it is listed in expect_failures,
# so every run without expect_failures also proves that the warning does not fire.

mock_provider "aws" {
  mock_data "aws_iam_policy_document" { defaults = { json = "{}" } }
  mock_data "aws_partition" { defaults = { partition = "aws", dns_suffix = "amazonaws.com", reverse_dns_prefix = "com.amazonaws" } }
  mock_data "aws_caller_identity" { defaults = { account_id = "123456789012", arn = "arn:aws:iam::123456789012:user/test" } }
  mock_resource "aws_iam_policy" { defaults = { arn = "arn:aws:iam::123456789012:policy/test" } }
  mock_resource "aws_iam_role" { defaults = { arn = "arn:aws:iam::123456789012:role/test" } }
  mock_resource "aws_iam_openid_connect_provider" { defaults = { arn = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.eu-west-1.amazonaws.com/id/TEST" } }
  mock_resource "aws_eks_cluster" {
    defaults = {
      arn                   = "arn:aws:eks:eu-west-1:123456789012:cluster/test"
      endpoint              = "https://test.gr7.eu-west-1.eks.amazonaws.com"
      identity              = [{ oidc = [{ issuer = "https://oidc.eks.eu-west-1.amazonaws.com/id/TEST" }] }]
      certificate_authority = [{ data = "dGVzdA==" }]
    }
  }
}
mock_provider "time" {}
mock_provider "tls" {}

override_data {
  target = data.aws_subnets.filtered
  values = { ids = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"] }
}

variables {
  region                               = "eu-west-1"
  cluster_version                      = "1.33"
  cluster_name                         = "test"
  tags                                 = {}
  node_security_group_additional_rules = {}
  vpc_id                               = "vpc-0123456789abcdef0"
  subnet_ids                           = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
}

#######################################
# Validation
#######################################

run "accepts_default" {
  command = plan
}

run "accepts_default_with_public_endpoint" {
  command = plan
  variables {
    cluster_endpoint_public_access = true
  }
}

run "accepts_single_host_cidr" {
  command = plan
  variables {
    cluster_endpoint_public_access       = true
    cluster_endpoint_public_access_cidrs = ["203.0.113.10/32"]
  }
}

run "accepts_several_cidrs" {
  command = plan
  variables {
    cluster_endpoint_public_access       = true
    cluster_endpoint_public_access_cidrs = ["203.0.113.10/32", "198.51.100.0/24"]
  }
}

run "rejects_address_without_prefix" {
  command = plan
  variables {
    cluster_endpoint_public_access_cidrs = ["203.0.113.10"]
  }
  expect_failures = [var.cluster_endpoint_public_access_cidrs]
}

run "rejects_ipv6_block" {
  command = plan
  variables {
    cluster_endpoint_public_access_cidrs = ["2001:db8::/32"]
  }
  expect_failures = [var.cluster_endpoint_public_access_cidrs]
}

run "rejects_empty_list" {
  command = plan
  variables {
    cluster_endpoint_public_access_cidrs = []
  }
  expect_failures = [var.cluster_endpoint_public_access_cidrs]
}

run "rejects_list_with_one_invalid_entry" {
  command = plan
  variables {
    cluster_endpoint_public_access_cidrs = ["203.0.113.10/32", "not-a-cidr"]
  }
  expect_failures = [var.cluster_endpoint_public_access_cidrs]
}

#######################################
# Check: restricted public endpoint without private endpoint
#######################################

run "warns_when_restricted_and_private_endpoint_disabled" {
  command = plan
  variables {
    cluster_endpoint_public_access       = true
    cluster_endpoint_private_access      = false
    cluster_endpoint_public_access_cidrs = ["203.0.113.10/32"]
  }
  expect_failures = [check.public-endpoint-restricted-without-private-endpoint]
}

run "no_warning_when_restricted_and_private_endpoint_enabled" {
  command = plan
  variables {
    cluster_endpoint_public_access       = true
    cluster_endpoint_private_access      = true
    cluster_endpoint_public_access_cidrs = ["203.0.113.10/32"]
  }
}

run "no_warning_when_list_is_open_and_private_endpoint_disabled" {
  command = plan
  variables {
    cluster_endpoint_public_access  = true
    cluster_endpoint_private_access = false
  }
}

run "no_warning_when_list_includes_open_range_among_others" {
  command = plan
  variables {
    cluster_endpoint_public_access       = true
    cluster_endpoint_private_access      = false
    cluster_endpoint_public_access_cidrs = ["203.0.113.10/32", "0.0.0.0/0"]
  }
}

run "no_warning_when_public_endpoint_disabled" {
  command = plan
  variables {
    cluster_endpoint_public_access       = false
    cluster_endpoint_private_access      = false
    cluster_endpoint_public_access_cidrs = ["203.0.113.10/32"]
  }
}
