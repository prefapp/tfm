# OVHcloud DNS Records

This context owns the records of one existing OVHcloud DNS zone. The zone, and the access to it, belong to the account administrator.

## Language

**Zone**:
An existing OVHcloud DNS zone. This context only reads it. It never creates, adopts or destroys it.
_Avoid_: Domain, hosted zone

**Managed record**:
A record declared in `records` and owned by Terraform: created when added, updated when changed and deleted when removed. Records created by anything else, such as `external-dns`, are not managed records.
_Avoid_: Entry, DNS config
