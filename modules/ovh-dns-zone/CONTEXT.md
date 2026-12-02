# OVHcloud DNS Zone

This context manages the existence of one OVHcloud DNS zone, either by adopting an existing one or by ordering a new one. It does not manage records or access to the zone.

## Language

**Zone**:
A DNS zone hosted by OVHcloud, identified by its name (for example `example.com`) and by an IAM URN.
_Avoid_: Domain (a registered domain name is a different OVHcloud product)

**Adoption**:
Importing a zone that already exists into the Terraform state without changing it. This is the default mode.
_Avoid_: Creation, migration

**Zone order**:
The OVHcloud order workflow (cart, checkout, payment) that creates a new zone. It only runs when `create_zone` is true.
_Avoid_: Provisioning

**Zone URN**:
The IAM identifier of the zone, used as the resource of an IAM policy by consumers such as `ovh-dns-access`.
_Avoid_: Zone ID
