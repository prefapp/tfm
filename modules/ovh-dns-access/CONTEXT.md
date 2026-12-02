# OVHcloud DNS Access

This context manages the service account, the IAM permissions and the published credentials that let a client manage the records of one existing OVHcloud DNS zone. It does not manage the zone or its records.

## Language

**Service account**:
An OVHcloud OAuth2 client with the `CLIENT_CREDENTIALS` flow, identified by a client ID and an IAM identity URN. This context creates exactly one per zone.
_Avoid_: User, API key, application key

**DNS policy**:
The IAM policy that grants a fixed set of `dnsZone` actions on a single zone. It never targets more than one zone.
_Avoid_: Role, permission group

**Additional identity**:
An IAM identity that already exists, such as another service account, that receives the same access through the DNS policy. This context never creates it or reads its credentials.
_Avoid_: Existing service account (ambiguous with the one created here)

**Credentials secret**:
An OVHcloud Secret Manager secret that stores a JSON object with the created service account's client ID, client secret and API endpoint.
_Avoid_: Token, kubeconfig
