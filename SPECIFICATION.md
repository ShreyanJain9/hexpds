# HexPDS Architecture & Specification

## Overview

HexPDS is an AT Protocol (ATProto) Personal Data Server (PDS) implementation written in Elixir. The AT Protocol is the foundation for decentralized social networks like Bluesky. A PDS hosts a user's data (their "repo"), resolves their identity, and serves their data to the broader network (like AppViews and Relays).

This document outlines the current architectural components, how they relate to the AT Protocol specifications, and identifies unfinished features and optimization opportunities.

## Directory Structure

The core source code is located in `lib/hexpds/`, with the following major components:

- **`auth/`**: Authentication and JWT management.
- **`car/`**: Content Addressable aRchives (CAR) encoding and decoding for ATProto repo exports.
- **`db/`**: Ecto-based database schemas and repositories. Main user database (`Hexpds.Database`) and per-user SQLite databases (`Hexpds.User.Sqlite`) for individual user repos.
- **`firehose/`**: WebSocket-based event streams (the "firehose") for distributing updates.
- **`mst/`**: Merkle Search Tree implementation, the core data structure used to store an ATProto repository.
- **`repo/`**: AT Protocol repository operations (commits, records).
- **`service/`**: Web server endpoints (Plug/Bandit) answering ATProto XRPC requests.

### Core Modules

- **`Hexpds.User`**: Main user schema. Handles authentication and creating new users. It maps a user's DID, handle, keys, and DB credentials.
- **`Hexpds.User.Sqlite`**: Manages dynamic Ecto Repositories. Each user has their own SQLite database located at `repos/<did>/repo.db`.
- **`Hexpds.MST`**: Elixir implementation of the Merkle Search Tree for repo state.
- **`Hexpds.Repo`**: High-level repository API for creating and managing records.
- **`Hexpds.CID` / `Hexpds.DagCBOR` / `Hexpds.Multicodec`**: Implementations of IPLD primitives. DAG-CBOR encoding is powered by a Rust NIF (`hexpds_dagcbor_internal`).
- **`Hexpds.K256`**: Cryptographic functions (secp256k1) via a Rust NIF (`hexpds_k256_internal`).
- **`Hexpds.DidGenerator` / `Hexpds.DidPlc`**: Decentralized Identifier operations, connecting with the `did:plc` directory.

## Current State

As noted in the `README`, HexPDS is currently a work in progress.

### Completed or Substantially Started Components
1. **Cryptographic Primitives**: `secp256k1` key generation, signing, and validation are complete via Rustler NIFs.
2. **DAG-CBOR / IPLD Primitives**: Complete (also using Rust NIFs for performance). CID, Multihash, and Multicodec encoding/decoding.
3. **Identity & DID PLC**: Creating and signing `did:plc` operations is implemented. Identity resolution is mostly complete.
4. **TID Generation**: Complete.
5. **Database Architecture**: Per-user SQLite dynamically loaded repos (`Hexpds.User.Sqlite`) is a novel and effective architecture for a PDS.
6. **MST**: Basic MST operations (add, get, serialization) are implemented, though splitting logic and some corner cases require further refinement (tests currently failing).
7. **Auth**: JWT generation and parsing is implemented.

### Unfinished Features
1. **Firehose**: Started but not complete. Needs the ability to emit events on repo updates via WebSockets.
2. **MST Completeness**: The splitting and merging logic of the Merkle Search Tree needs to exactly match the ATProto specification to generate valid root CIDs.
3. **Repo Commits**: The `Hexpds.Repo.create_record` function correctly creates an Ecto block but notes: `Obviously MST and Commits stuff are missing here`. This needs to tie into the MST and sign the commit object.
4. **Blobs**: `getBlob` and `listBlobs` are somewhat started, but `uploadBlob` is blocked or unfinished.
5. **Lexicon Validation**: Not currently planned, but standard PDS implementations usually validate records against Lexicons before storing.
6. **Moderation / Preferences**: Not started.

## Optimization Opportunities

1. **MST Storage & Caching**:
   - Currently, MST nodes are loaded dynamically via Agents or DB calls.
   - **Optimization**: Implement a fast LRU cache (e.g., using Nebulex or ETS directly) for frequently accessed MST nodes to speed up repo syncs and Firehose event generation.
2. **Rust NIFs Configuration**:
   - The project correctly uses `Rustler` for CPU-intensive tasks like `K256` and `DAG-CBOR`.
   - **Optimization**: Ensure `DirtyNifs` are correctly scheduled for longer-running CBOR operations to avoid blocking the Erlang schedulers.
3. **Database Connection Pooling**:
   - Using a separate SQLite database per user (`repos/<did>/repo.db`) is great for isolation.
   - **Optimization**: Dynamically starting and stopping the Ecto Repo per request (`Supervisor.stop(repo)` inside `Hexpds.User.Sqlite.exec`) will have high overhead. A pool of active User DB connections or a supervisor that keeps recently-active User DBs alive with a timeout would vastly improve concurrent request performance.
4. **Bulk Writes**:
   - Repo syncs often involve writing many blocks at once. Ensure `put_blocks` and `create_record` can batch database inserts.

## Recommended Next Steps for Implementation

1. **Fix the MST**: Ensure the `Hexpds.MST` completely adheres to the deterministic structure of the AT Protocol MST, making sure all edge cases in `split_node` and `extract_value` pass the tests.
2. **Implement Commits**: Connect the MST to `Hexpds.Repo`. When a record is added, it should add to the MST, calculate the new Root CID, generate a Commit object, and sign it with the user's `signing_key`.
3. **Connect the Firehose**: Once Commits are generated, publish the event to the `syn` or `pg` cluster so the `Hexpds.Firehose.Websocket` can broadcast it to Relays.
4. **Finalize Blob Uploads**: Implement chunking and storage for media uploads.
