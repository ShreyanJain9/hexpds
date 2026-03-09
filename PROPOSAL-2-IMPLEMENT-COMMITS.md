# Proposal 2: Implement Repository Commits

## Problem Statement

The `Hexpds.Repo.create_record/4` function currently saves a record as a DAG-CBOR block using `Hexpds.EctoBlockStore`, but it explicitly notes that MST and Commit logic are missing. In the AT Protocol, every change to a user's repository must result in an updated MST and a signed `Commit` object pointing to the new MST root. Without this, Relays cannot cryptographically verify user data.

## Proposed Solution

We need to wire the MST operations into the Repo module and generate standard ATProto Commit objects.

### 1. Wire the MST to Repo Updates

When a new record is created, updated, or deleted via `Hexpds.Repo`:
1. Retrieve the user's current MST root CID from the database.
2. Load the MST using `Hexpds.MST.load/3`.
3. Add, update, or delete the record's CID in the MST at the path `collection/rkey`.
4. Compute the new MST root CID via `Hexpds.MST.get_pointer/1`.
5. Persist the new MST nodes to the block store.

### 2. Generate the Commit Object

Create a new module, `Hexpds.Repo.Commit`, to handle the construction of the Commit DAG-CBOR object. The Commit object structure must look like:

```json
{
  "did": "did:plc:123...",
  "version": 3,
  "rev": "<TID>",
  "prev": "<Previous_Commit_CID>",
  "data": "<New_MST_Root_CID>",
  "sig": "<SignatureBytes>"
}
```

### 3. Implement Cryptographic Signing

1. Fetch the user's `signing_key` from the `Hexpds.User` schema.
2. Serialize the Commit object (excluding the `sig` field) to DAG-CBOR using `Hexpds.DagCBOR.encode/1`.
3. Sign the serialized bytes using `Hexpds.K256.sign/2`.
4. Append the signature to the Commit object and serialize it again to generate the final Commit block.
5. Save the Commit block to the block store and update the user's root pointer in the database.

### 4. Concurrency Control

- Repo updates for a single user must be strictly sequential to prevent split-brain MST states.
- Implement a GenServer or a global lock (via `syn` or database transactions) for each user DID to queue repo writes.

## Effort and Impact

- **Effort:** Medium. Relies heavily on the completion of the MST (Proposal 1).
- **Impact:** High (Blocking). Without signed commits, the PDS cannot federate data to the ATProto network.
