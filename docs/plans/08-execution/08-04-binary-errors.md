# 08-04 Binary download + error classification

> **Status:** ⬜ todo
> **Spec:** §4.6 binary downloads + error classification table
> **Estimated effort:** 3 hours
> **Depends on:** [08-03 Streaming](08-03-streaming.md)
> **Blocks:** [09-01 Store + logger](../09-audit/09-01-store-logger.md)

## Why
Binary responses (PDFs, images, CSV exports) — ~10% of requests. Errors are classified so the UI can give the right hint.

## Acceptance criteria
- [ ] **Binary detection**: `Content-Type: application/octet-stream`, `image/*`, `application/pdf`, `application/zip`, `Content-Disposition: attachment`.
- [ ] `URLSession.download(for:)` → temp file in `~/Library/Caches/CORE/downloads/<request-id>.bin`.
- [ ] UI: card result panel shows:
  - Filename (from `Content-Disposition` or URL).
  - Size (formatted).
  - Content-type icon (image → preview thumbnail; PDF → PDF icon; otherwise generic).
  - "Save as…" button → `NSSavePanel` copies file to user-chosen path.
  - "Reveal in Finder" button (for cached temp).
- [ ] **Cache cleanup**: temp downloads automatically deleted after 24 hours (LaunchAgent or app-startup task).

- [ ] **Error classification table** (§4.6):
  | Category | Trigger | UX |
  |---|---|---|
  | Network unreachable | `NSURLErrorNotConnectedToInternet`, `-1009` | Banner "No network" + Retry |
  | Timeout | `NSURLErrorTimedOut`, `-1001` | Banner with timeout value + Retry |
  | TLS error | `NSURLErrorServerCertificateUntrusted` | Red banner, no Retry |
  | HTTP 4xx (validation) | 400, 422 | Inline field highlight by `errors[*].path` |
  | HTTP 401/403 (auth) | 401, 403 | "Fix auth" button → §4.3 |
  | HTTP 429 | 429 + `Retry-After` | Auto-disable button for N seconds |
  | HTTP 5xx | 500, 502, 503 | Banner + Retry with exp backoff |
  | Cancelled | `CancellationError` | Grey banner, no audit-failure |

## Implementation notes
- Image preview — `NSImage(contentsOf:)` from temp URL.
- Temp file cleanup — robustly handles app crashes (orphan files removed at next start if >24h old).
- `Retry-After` header parser: integer (seconds) or HTTP-date.

## Tests required
- [ ] Unit: download → save-as → file copied correctly.
- [ ] Unit: error classifier maps URLError codes → category correctly.
- [ ] Unit: 429 + Retry-After → button disabled for the correct duration.

## Definition of done
- [ ] All AC passed
- [ ] Cleanup task works across restart

---

← Previous: [08-03 Streaming](08-03-streaming.md) | ↑ [Index](../README.md) | Next: [09-01 Store + logger →](../09-audit/09-01-store-logger.md)
