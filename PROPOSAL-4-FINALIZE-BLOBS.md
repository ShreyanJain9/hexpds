# Proposal 4: Finalize Blob Uploads

## Problem Statement

The AT Protocol handles media (images, videos) via "blobs". Currently, `getBlob` and `listBlobs` have partial implementations, but `uploadBlob` (`com.atproto.repo.uploadBlob`) is blocked. Blobs need to be chunked, stored efficiently, assigned a CID, and validated against size/type constraints before being referenced in repository records.

## Proposed Solution

Implement the `/xrpc/com.atproto.repo.uploadBlob` endpoint with streaming, storage, and quota management.

### 1. HTTP Streaming and Chunking

- Update the Plug/Bandit router to handle raw binary bodies for the `uploadBlob` endpoint.
- Since blobs can be up to 50MB, do not load the entire body into memory. Stream the incoming request body to disk or a temporary storage location.

### 2. Blob CID Generation

As the blob is streaming, compute its SHA-256 hash.
- Once the stream is complete, generate a CID for the blob (usually CIDv1, raw codec, sha2-256 multihash).
- Verify the blob size against PDS limits.
- Identify the MIME type (either from the `Content-Type` header or by using magic bytes detection).

### 3. Blob Storage

- Move the blob from temporary storage to its permanent location.
- **Local Storage:** Store in a directory structure like `data/blobs/<did>/<cid>`.
- **Cloud Storage (Optional):** Add an abstraction layer (e.g., `Hexpds.Blob.Store`) allowing blobs to be uploaded directly to AWS S3 or Cloudflare R2 using `ExAws`.

### 4. Database Tracking

- Create a `Hexpds.Blob.Record` Ecto schema.
- Insert a record tying the Blob CID to the User DID, including metadata like byte size, MIME type, and upload timestamp.
- This table will be used by `listBlobs` and to track storage quotas for users.

### 5. XRPC Response

- Return the standard ATProto blob JSON object:
  ```json
  {
    "blob": {
      "$type": "blob",
      "ref": { "$link": "<Blob_CID>" },
      "mimeType": "image/jpeg",
      "size": 102400
    }
  }
  ```

### 6. Cleanup & Garbage Collection

- Implement a background worker (e.g., via `Oban` or a standard `Task`) that periodically scans the Blob tracking table.
- If a blob is uploaded but not referenced in any user record within 24 hours, delete it to prevent storage exhaustion by orphaned blobs.

## Effort and Impact

- **Effort:** Medium. Streaming file uploads and chunking are well-documented in Elixir/Plug, but requires careful resource management.
- **Impact:** Medium-High. Required for users to post images or avatars, which is critical for social networking applications.
