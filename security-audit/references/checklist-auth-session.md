# Auth and session checklist

Most serious web vulnerabilities are access-control bugs, and greps can't find them: they are a check that is missing. Read every entry point and ask "who is allowed to do this, and where is that enforced?"

## Contents
1. Passwords
2. JWT
3. Cookies and sessions
4. CSRF
5. OAuth / OIDC
6. Broken access control
7. Multi-tenant isolation
8. Account flows (reset, verification, MFA)

## 1. Passwords
- Hashing: `argon2id`, `bcrypt` (cost ≥ 10) or `scrypt`. Not MD5, SHA-1, SHA-256 alone, or any unsalted or homemade scheme. Compare hashes with the library's verify function, not `===`.
- Password policy: minimum length (≥ 8, better 12), no maximum below 64, no silent truncation (bcrypt ignores bytes after 72).
- Default or seeded admin credentials in migrations, seeds or docs that would also run in production.

## 2. JWT
- **Verification:** `jwt.verify` with the key and an explicit `algorithms` list. Flag `jwt.decode` used to make auth decisions, `algorithms` that includes `none`, or accepting both HS256 and RS256 with the same key (algorithm confusion).
- **Claims:** `exp` enforced (no `ignoreExpiration: true`), `iss` and `aud` checked when tokens come from an external identity provider, `nbf` respected.
- **Secret:** HS256 secrets that are short, hardcoded, or shared across environments.
- **Lifetime and revocation:** access tokens of hours or days with no way to revoke (logout, password change, account disabled). Refresh tokens should rotate on use and be revocable server-side.
- **Storage:** see the frontend checklist, section 4.
- **Payload:** JWTs are signed, not encrypted; flag personal or sensitive data in the payload.

## 3. Cookies and sessions
- Session and auth cookies need `HttpOnly`, `Secure` (in production) and `SameSite=Lax` or `Strict`. `SameSite=None` requires `Secure` and a CSRF defense.
- Session ID regenerated after login and privilege change (session fixation): `req.session.regenerate`, or a new token issued.
- Logout invalidates the session server-side, not only by clearing the cookie.
- Session secret (`express-session` `secret`, `cookie-parser` secret, `NEXTAUTH_SECRET`/`AUTH_SECRET`) hardcoded or weak.
- Idle and absolute timeouts exist for sensitive applications.

## 4. CSRF
- Needed when auth travels automatically with the request (cookies, HTTP basic auth) on state-changing requests. Not needed for APIs that only accept a bearer token in a header.
- Defenses: `SameSite=Lax/Strict` cookies **plus** no state change on `GET`, or a CSRF token (`csrf-csrf`, framework built-ins), or an `Origin`/`Referer` check. Next.js server actions compare `Origin` with `Host` by default; check `serverActions.allowedOrigins` isn't too broad.
- Flag: CSRF middleware disabled or excluded for routes that change state, state changes on `GET`, CORS that allows credentials from other origins (see the infra checklist).

## 5. OAuth / OIDC
- Authorization code flow with **PKCE** for SPAs and mobile apps; no implicit flow (`response_type=token`).
- `state` generated randomly, bound to the user's session, and checked on the callback (login CSRF). `nonce` checked in the ID token.
- `redirect_uri` registered exactly at the provider, not with wildcards; the app doesn't build it from request headers (`Host`, `X-Forwarded-Host`) without an allowlist.
- ID token validated (signature, `iss`, `aud`, `exp`) before trusting its claims. Access tokens from the provider are not used as proof of identity for your own API unless validated for your audience.
- Account linking by email: a provider that doesn't verify emails lets an attacker sign in as someone else. Check `email_verified`.
- Client secrets only on the server.

## 6. Broken access control
- **Missing authentication:** list every route and server action from the attack-surface step and check that each one is behind auth, or deliberately public.
- **Missing authorization (IDOR):** handlers that load a record by an ID from the request (`/orders/:id`, `?userId=`) without checking that it belongs to the caller or their organization. The check must be in the query (`WHERE id = $1 AND owner_id = $2`) or right after the load.
- **Function-level:** admin routes protected only by hiding the button, or by a role read from the request body or a client-editable claim.
- **Client-only checks:** route guards, hidden menu items or disabled buttons in the frontend without the same check on the server. In a frontend-only repo whose API is elsewhere, list server-side enforcement as a coverage gap instead of a finding.
- **Next.js:** `middleware.ts` matchers that miss routes, API routes or server actions that assume the middleware ran, layouts that check auth but pages/actions under them that don't.
- **Updates and deletes:** ownership checked on read but not on update/delete; bulk endpoints that check the first item only.

## 7. Multi-tenant isolation
- Where does the tenant ID come from? It must come from the authenticated session or a verified token claim, never from a header, query parameter or body the client sets.
- Every query on tenant data filters by tenant, enforced in one place (a repository layer, a scoped DB client, PostgreSQL row-level security), not repeated by hand in each handler.
- Caches, file storage paths, search indexes and background jobs are keyed by tenant too.
- Admin or support tooling that crosses tenants is restricted and audited.

## 8. Account flows
- Password reset tokens: random (≥ 128 bits from a CSPRNG, not `Math.random`), single-use, short expiry, stored hashed; reset invalidates other sessions. The reset link host doesn't come from the request's `Host` header (host header poisoning).
- Email verification and invitation tokens: same rules. Invitations bind to the invited email.
- MFA: can't be skipped by calling the next step's endpoint directly; OTP attempts are rate-limited; recovery codes stored hashed.
- Email or phone change requires re-authentication or confirmation from the old address.
