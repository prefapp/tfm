# OVHcloud DNS Access

This context manages the identity, the IAM permissions and the published credentials that let a client manage the records of one existing OVHcloud DNS zone. It does not manage the zone or its records.

## Language

**Service account**:
An OVHcloud OAuth2 client with the `CLIENT_CREDENTIALS` flow, identified by a client ID and an IAM identity URN.
_Avoid_: User, API key, application key

**DNS policy**:
The IAM policy that grants a fixed set of `dnsZone` actions on a single zone to the service account. It never targets more than one zone.
_Avoid_: Role, permission group

**Credentials secret**:
An OVHcloud Secret Manager secret that stores a JSON object with the service account's client ID, client secret and API endpoint.
_Avoid_: Token, kubeconfig

**Adoption**:
Importing an existing service account or policy into the Terraform state without changing it, through `import_existing`.
_Avoid_: Migration, creation

**Managed vs referenced identity**:
A managed identity is owned by this context (created or adopted). A referenced identity already exists and is only read or named, so its secret is not available unless it is provided.
_Avoid_: Existing identity (ambiguous with an adopted one)
