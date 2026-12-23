# The checks are warnings, not errors. So the user will be able to continue with the apply.
# docs: https://developer.hashicorp.com/terraform/tutorials/configuration-language/checks
check "public-endpoint-restricted-without-private-endpoint" {

  assert {

    condition = !(
      var.cluster_endpoint_public_access &&
      !var.cluster_endpoint_private_access &&
      !contains(var.cluster_endpoint_public_access_cidrs, "0.0.0.0/0")
    )

    error_message = "The public endpoint is restricted and the private endpoint is disabled: nodes and in-VPC clients can only reach the API if their egress IPs are in cluster_endpoint_public_access_cidrs. Enable cluster_endpoint_private_access or include those IPs."

  }

}
