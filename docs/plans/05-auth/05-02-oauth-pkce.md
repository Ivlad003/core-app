# 05-02 OAuth 2.0 PKCE + ASWebAuthenticationSession

> **Status:** ⬜ todo
> **Spec:** §4.3 OAuth 2.0
> **Estimated effort:** 4 hours
> **Depends on:** [05-01 Simple auth](05-01-simple-auth.md)
> **Blocks:** [05-03 Universal Links](05-03-universal-links.md)

## Why
OAuth is the most complex auth scheme but necessary for most enterprise APIs (GitHub, Google, Slack, Atlassian). PKCE is a security must-have for native apps.

## Acceptance criteria
- [ ] `OAuthFlow` actor with:
  - `authorize(source: Source) async throws -> OAuthTokens`
  - `refresh(source: Source) async throws -> OAuthTokens`
- [ ] **Authorization Code + PKCE (S256, mandatory)**:
  - `code_verifier` = 64 bytes from `SecRandomCopyBytes`
  - `code_challenge` = `BASE64URL(SHA256(verifier))`
  - `state` = 32 bytes from `SecRandomCopyBytes`
- [ ] `state` + `code_verifier` are stored in the Keychain (temporarily, until callback) under key `oauth_pending_<source-id>`.
- [ ] **`ASWebAuthenticationSession`**: invoked with `prefersEphemeralWebBrowserSession = true` (default).
- [ ] Callback parsing → token-exchange request (POST `tokenEndpoint`):
  - Form-urlencoded: `grant_type=authorization_code`, `code`, `code_verifier`, `redirect_uri`, `client_id`.
  - Response → `OAuthTokens` (`access_token`, `refresh_token?`, `expires_in?`, `scope?`, `token_type?`).
- [ ] Tokens saved to the Keychain as a JSON blob via `KeychainService`.
- [ ] **State validation**: callback `state` must match what was stored. Otherwise — `oauth.state_mismatch` + cleanup of partial Keychain entries (§G-P3).
- [ ] **Code verifier presence check**: a callback without a prior authorize step (verifier missing) → alert "Suspected authorization interception".

## Implementation notes
- `ASWebAuthenticationSession` API — an async/await wrapper is needed (not provided by Apple in macOS 14).
- PKCE S256 helper — `CryptoKit.SHA256`.
- `CodeChallengeMethod` must be `S256`, not `plain`.

## Tests required
- [ ] Unit: PKCE generation correctness (challenge = SHA-256(verifier) in base64url).
- [ ] Unit: state mismatch → throws `oauth.state_mismatch` + cleanup invoked.
- [ ] Manual: real OAuth flow with a GitHub OAuth app.

## Definition of done
- [ ] All AC passed
- [ ] Integration with the 05-04 OAuthCoordinator

---

← Previous: [05-01 Simple auth](05-01-simple-auth.md) | ↑ [Index](../README.md) | Next: [05-03 Universal Links →](05-03-universal-links.md)
