# Proposal 3: Connect the Firehose

## Problem Statement

The Firehose is the WebSocket endpoint (`/xrpc/com.atproto.sync.subscribeRepos`) that Relays connect to in order to receive real-time updates about repository changes. Currently, the `firehose` directory contains scaffolding (`firehose.ex`, `websocket.ex`), but events are not being generated or broadcasted when repository changes occur.

## Proposed Solution

Implement an event bus that captures repository commits and broadcasts them to connected WebSocket clients via CAR (Content Addressable aRchives) slices.

### 1. The Event Bus (`pg` / `syn`)

HexPDS already includes the `syn` dependency, which is perfect for pub/sub.
- Create a Firehose topic: `Hexpds.Firehose.Topic`.
- When `Hexpds.Repo` successfully creates a Commit (Proposal 2), it should publish a `RepoAppend` event to this topic.
- The event payload must contain the new Commit CID, the affected record paths, and the blocks required to reconstruct the change.

### 2. CAR Slice Generation

Relays expect firehose events to contain a "CAR slice" — a binary blob containing the Commit object, the new MST nodes, and the actual Record blocks.
- Utilize the `Hexpds.Car.Writer` to bundle the relevant blocks.
- Traverse the MST from the new root down to the changed leaves to collect the specific MST nodes that changed since the `prev` commit.
- Pack these into a binary CAR stream.

### 3. WebSocket Broadcasting (`Hexpds.Firehose.Websocket`)

- Update the Bandit WebSocket handler to subscribe to the `syn` Firehose topic upon client connection.
- When an event is received from the bus, format it as a `com.atproto.sync.subscribeRepos#commit` message.
- The message is encoded using DAG-CBOR and sent over the WebSocket connection to the Relay.

### 4. Sequence Numbers and History

- The firehose requires a sequential, strictly increasing sequence number (`seq`) for all events.
- Implement a global sequential counter (e.g., a Postgres sequence or a dedicated GenServer synced to SQLite) to stamp events.
- Implement a buffer or database table to store recent firehose events so Relays can request historical events using the `cursor` parameter on connection.

## Effort and Impact

- **Effort:** High. Requires careful handling of binary streaming, pub/sub architectures, and strictly ordered events.
- **Impact:** High. The Firehose is the primary mechanism by which a PDS participates in the wider Bluesky/ATProto federation.
