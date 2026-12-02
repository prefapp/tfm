<!-- BEGIN_TF_DOCS -->
# **OVHcloud DNS Access Terraform Module**

## Overview

This module creates the access an external DNS controller, such as `external-dns`, needs to manage the records of one existing OVHcloud DNS zone. It creates three things:

- **A service account** dedicated to the zone: an OAuth2 client with the `CLIENT_CREDENTIALS` flow, named `dns-manager-<zone>` by default.
- **An IAM policy** that grants `allowed_actions` on that zone, and only on that zone. It applies to the new service account and, optionally, to other identities such as a service account that already exists (`additional_identity_urns`).
- **A credentials secret** in OVHcloud Secret Manager (OKMS) with `client_id`, `client_secret` and `endpoint` as JSON. The OKMS service is `okms_id`. The path defaults to `dns/<zone>/service-account` and can be overridden with `secret_path`.

The zone itself is never created or changed here. It is referenced by `zone_name`, or by `zone_urn` when it comes from another module such as `ovh-dns-zone`.

## Key Features

- **Least privilege by construction**: the policy targets the URN of a single zone, and `allowed_actions` rejects wildcards and anything that is not a `dnsZone:apiovh:*` action.
- **Specific names by default**: the service account, the policy and the secret path derive from the zone, so they stay unique in a shared account. Each one can be overridden.
- **Several identities, one policy**: `additional_identity_urns` gives the same access to identities that already exist, without creating or changing them.
- **Credentials delivered through OKMS**: the secret is created in the OKMS service you choose.

## Basic Usage

```hcl
module "ovh_dns_access" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-dns-access?ref=ovh-dns-access-v0.1.0"

  zone_name = "example.com"
  okms_id   = "00000000-0000-0000-0000-000000000000"
}
```

### Also grant access to an existing service account

```hcl
module "ovh_dns_access" {
  source = "git::https://github.com/prefapp/tfm.git//modules/ovh-dns-access?ref=ovh-dns-access-v0.1.0"

  zone_name   = "example.com"
  okms_id     = "00000000-0000-0000-0000-000000000000"
  secret_path = "dns/example/ovh"

  additional_identity_urns = [
    "urn:v1:eu:identity:credential:account-ovh/oauth2-EU.0000000000000000",
  ]
}
```

## Permissions

The credentials that run this module need:

| Operation | OVHcloud permissions needed |
|---|---|
| Create the service account and the policy | Account-level IAM permissions to create OAuth2 clients and policies. These actions apply to the whole account and cannot be restricted by name or prefix. |
| Create the secret | Permission to create secrets in the OKMS service. |
| Read the zone (`zone_urn = null`) | Read access to the zone. Pass `zone_urn` to avoid it. |

The policy created by this module is scoped to one zone, but **creating** policies and OAuth2 clients is not: it is an account-wide capability. Run this module with a dedicated, tightly controlled credential.

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >=1.5.0 |
| <a name="requirement_ovh"></a> [ovh](#requirement\_ovh) | >= 2.20.0, < 3.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_ovh"></a> [ovh](#provider\_ovh) | 2.26.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [ovh_iam_policy.dns](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/iam_policy) | resource |
| [ovh_me_api_oauth2_client.dns](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/me_api_oauth2_client) | resource |
| [ovh_okms_secret.credentials](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret) | resource |
| [ovh_domain_zone.this](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/domain_zone) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_additional_identity_urns"></a> [additional\_identity\_urns](#input\_additional\_identity\_urns) | IAM identity URNs that receive the same access as the service account created by this module, for example a service account that already exists. Format: urn:v1:<region>:identity:credential:<account>/oauth2-<client\_id>. | `list(string)` | `[]` | no |
| <a name="input_allowed_actions"></a> [allowed\_actions](#input\_allowed\_actions) | IAM actions granted on the zone. Wildcards are not accepted. The default is the minimum set an external DNS controller needs to read and write records. | `list(string)` | <pre>[<br/>  "dnsZone:apiovh:get",<br/>  "dnsZone:apiovh:soa/get",<br/>  "dnsZone:apiovh:record/get",<br/>  "dnsZone:apiovh:record/create",<br/>  "dnsZone:apiovh:record/edit",<br/>  "dnsZone:apiovh:record/delete",<br/>  "dnsZone:apiovh:refresh"<br/>]</pre> | no |
| <a name="input_endpoint"></a> [endpoint](#input\_endpoint) | OVHcloud API endpoint name stored in the secret. | `string` | `"ovh-eu"` | no |
| <a name="input_okms_id"></a> [okms\_id](#input\_okms\_id) | OVHcloud Secret Manager (OKMS) service ID where the credentials secret is created. | `string` | n/a | yes |
| <a name="input_policy_description"></a> [policy\_description](#input\_policy\_description) | Description of the IAM policy. Defaults to a generated text. | `string` | `null` | no |
| <a name="input_policy_name"></a> [policy\_name](#input\_policy\_name) | Name of the IAM policy, which must be unique in the account. Defaults to the service account name. | `string` | `null` | no |
| <a name="input_secret_path"></a> [secret\_path](#input\_secret\_path) | OKMS path of the credentials secret. Defaults to dns/<zone\_name with dots replaced by dashes>/service-account. It must be new and is immutable after creation. | `string` | `null` | no |
| <a name="input_service_account_description"></a> [service\_account\_description](#input\_service\_account\_description) | Description of the OAuth2 service account. Defaults to a generated text. | `string` | `null` | no |
| <a name="input_service_account_name"></a> [service\_account\_name](#input\_service\_account\_name) | Name of the OAuth2 service account, which must be unique in the account. Defaults to dns-manager-<zone\_name with dots replaced by dashes>. | `string` | `null` | no |
| <a name="input_zone_name"></a> [zone\_name](#input\_zone\_name) | Name of the existing DNS zone the service account gets access to, for example example.com. | `string` | n/a | yes |
| <a name="input_zone_urn"></a> [zone\_urn](#input\_zone\_urn) | IAM URN of the zone. When null it is read with the ovh\_domain\_zone data source, which needs read access to the zone. Pass the zone\_urn output of ovh-dns-zone to avoid that read. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_allowed_actions"></a> [allowed\_actions](#output\_allowed\_actions) | IAM actions granted on the zone. |
| <a name="output_client_id"></a> [client\_id](#output\_client\_id) | Client ID of the OAuth2 service account. |
| <a name="output_identity_urn"></a> [identity\_urn](#output\_identity\_urn) | IAM identity URN of the service account created by this module. |
| <a name="output_okms_secret_path"></a> [okms\_secret\_path](#output\_okms\_secret\_path) | OKMS path of the credentials secret. |
| <a name="output_policy_id"></a> [policy\_id](#output\_policy\_id) | ID of the IAM policy. |
| <a name="output_service_account_name"></a> [service\_account\_name](#output\_service\_account\_name) | Name of the OAuth2 service account. |
| <a name="output_zone_urn"></a> [zone\_urn](#output\_zone\_urn) | IAM URN of the zone the policy applies to. |

## Lifecycle and Security Notes

- The client secret is stored in the Terraform state, and the OKMS secret contains the same value. Use an encrypted backend with tightly restricted access.
- With OVH provider 2.21.0, `ovh_okms_secret` has no import support. The `secret_path` must be new and unused, and it is immutable after creation. Destroying the Terraform resource deletes the secret.
- `additional_identity_urns` only adds identities to the policy. They keep their own credentials, which this module never reads or publishes: the secret holds the credentials of the service account created here.
- Names must be unique in the OVHcloud account, which can be shared. The defaults include the zone name for that reason.
- Removing the policy takes the access away immediately. Removing the service account invalidates its credentials.
- Provider constraints are declared in `versions.tf`. The repository does not commit `.terraform.lock.hcl`. The module does not configure the `ovh` provider; credentials come from the caller or the provider's normal environment configuration.

## Examples

- [Basic](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-access/_examples/basic) — every default.
- [Additional identity](https://github.com/prefapp/tfm/tree/main/modules/ovh-dns-access/_examples/additional-identity) — explicit names and an existing service account.

## Resources

- **OVH Terraform Provider**: [`ovh_me_api_oauth2_client`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/me_api_oauth2_client)
- **OVH Terraform Provider**: [`ovh_iam_policy`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/iam_policy)
- **OVH Terraform Provider**: [`ovh_okms_secret`](https://registry.terraform.io/providers/ovh/ovh/latest/docs/resources/okms_secret)
- **OVH Terraform Provider**: [`ovh_domain_zone` data source](https://registry.terraform.io/providers/ovh/ovh/latest/docs/data-sources/domain_zone)

## Support

For questions about this module, use the repository issue tracker or the owning infrastructure team.
<!-- END_TF_DOCS -->