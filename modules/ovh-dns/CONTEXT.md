# OVHcloud DNS

This context owns one OVHcloud DNS zone, the records declared for it, and the access that lets a controller such as `external-dns` manage more records in it.

## Language

**Zone**:
An OVHcloud DNS zone. It is adopted when it already exists and ordered when `create_zone` is true. It is never destroyed by this context.
_Avoid_: Domain, hosted zone

**Managed record**:
A record declared in `records` and owned by Terraform: created when added, updated when changed and deleted when removed. Records created by anything else, such as `external-dns`, are not managed records.
_Avoid_: Entry, DNS config

**Service account**:
An OVHcloud OAuth2 client with the `CLIENT_CREDENTIALS` flow, identified by a client ID and an IAM identity URN. This context creates exactly one per zone.
_Avoid_: User, API key, application key

**DNS policy**:
The IAM policy that grants a fixed set of `dnsZone` actions on the zone. It never targets more than one zone.
_Avoid_: Role, permission group

**Additional identity**:
An IAM identity that already exists, such as another service account, that receives the same access through the DNS policy. This context never creates it or reads its credentials.
_Avoid_: Existing service account (ambiguous with the one created here)

**Credentials secret**:
An OVHcloud Secret Manager secret that stores a JSON object with the created service account's client ID, client secret and API endpoint.
_Avoid_: Token, kubeconfig
