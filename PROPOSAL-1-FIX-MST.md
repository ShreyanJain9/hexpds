# Proposal 1: Fix the Merkle Search Tree (MST)

## Problem Statement

The current MST implementation in `Hexpds.MST` does not fully adhere to the deterministic structure required by the AT Protocol. While basic add, get, and serialization functionalities exist, the node splitting logic is overly simplified (splitting by array index rather than key layers). As a result, the generated root CIDs for identical sets of keys are non-deterministic, causing compatibility issues with other AT Protocol implementations and failing internal tests related to tree integrity and key retrieval after splits.

## Proposed Solution

To make the MST deterministic and compliant with the AT Protocol, we must implement a correct layer-based splitting and promotion algorithm.

### 1. Implement Layer Calculation

The AT Protocol MST uses the SHA-256 hash of a key to determine its "layer" in the tree. The layer is determined by counting the number of leading zeros in the hash.

- Update `Hexpds.MST.Util.leading_zeros_on_hash/1` to ensure it precisely matches the bit-level counting specified in the AT Protocol.
- Every leaf node must carry its computed layer.

### 2. Rewrite Node Splitting (`split_node`)

Currently, `split_node` divides entries in half. This must be rewritten to split based on layers.

- When a node exceeds the maximum entry limit (`max_entries = 32`), we must find the entry with the **highest layer**.
- This entry is "promoted" to the parent node.
- The entries to the left of the promoted entry form the left subtree, and the entries to the right form the right subtree.
- If the node is the root, a new root node is created containing the promoted entry and pointers to the two new subtrees.

### 3. Rewrite Node Merging (`merge_node`)

When entries are deleted, nodes may underflow.
- Implement a `merge_node` function that joins adjacent subtrees if their combined size is below `max_entries`.
- This requires demoting a key from the parent node to act as the divider in the merged node.

### 4. Enhance `get` and `extract_value`

The current tree traversal (`Hexpds.MST.get/2`) uses fallback linear searches because the tree structure is currently unreliable.
- Once splitting is fixed, revert `get` to standard O(log N) binary search traversal.
- Ensure that `extract_value` strictly follows subtree pointers based on the key comparison (`<`, `>`, `==`).

### 5. Testing

- Remove the fallback linear search hacks in `hexpds_mst_test.exs`.
- Add deterministic test cases: Insert 100 randomly ordered keys, compute the root CID, then insert the same 100 keys in a different order and assert the root CIDs match exactly.

## Effort and Impact

- **Effort:** Medium. Requires deep understanding of MST algorithms and careful handling of recursive data structures in Elixir.
- **Impact:** High (Blocking). A correct MST is mandatory for the PDS to sync data with Relays and AppViews. Without deterministic CIDs, the PDS is broken.
