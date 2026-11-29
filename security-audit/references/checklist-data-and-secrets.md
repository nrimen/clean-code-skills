# Data and secrets checklist

## Contents
1. Hardcoded credentials
2. `.env` and key files in git
3. Secrets in git history
4. Personal data (PII)
5. Encryption in transit and at rest
6. PostgreSQL: least privilege and row-level security
7. Backups and exports
8. Sensitive fields in logs and errors

## 1. Hardcoded credentials
- API keys, tokens, passwords, private keys, connection strings with passwords, in source, config, tests, fixtures, Docker files, CI files or docs. `scan_secrets.sh` finds the common shapes; also read config modules and seeds by hand.
- Decide if a hit is real: test keys (`sk_test_`), placeholders (`changeme`, `xxx`, `<your-key>`), and public-by-design keys are not committed secrets. A live key (`sk_live_`, a cloud key, a database password used in a deployed environment) is at least High.
- Report: type, file, line, first 4 characters + `***`. Never the value. Remediation is always **rotate first**, then move to environment variables or a secret manager, then clean history if needed.

## 2. `.env` and key files in git
- Tracked `.env`, `.env.local`, `.env.production`, `*.pem`, `*.key`, `id_rsa`, `*.p12`, `*.pfx`, `credentials.json`, service-account JSON, `.npmrc` with an auth token. `.env.example` with placeholder values is fine.
- `.gitignore` missing these patterns: hardening, unless a secret file is already tracked (then it's a finding).
- Docker build context: a `.env` copied into an image because `.dockerignore` doesn't exclude it.

## 3. Secrets in git history
- A secret deleted in a later commit is still in every clone and fork. `scan_secrets.sh` checks recent history; report a history-only secret with the commit's short SHA, never the value.
- Severity: as if it were still in the tree, unless the user confirms it was rotated. Fix: rotate, then optionally rewrite history (`git filter-repo`) knowing that forks and clones keep the old copy.

## 4. Personal data (PII)
- Collect only what's needed. Flag sensitive fields (government IDs, health data, precise location, payment data) stored without a clear need, or returned by APIs that don't need them: `SELECT *` or full-model serialization returning `passwordHash`, internal flags, other users' emails.
- Card data: the app should never see raw card numbers; use the payment provider's hosted fields or Checkout.
- Deletion: is there a way to delete or anonymize a user's data, including backups, logs and analytics?

## 5. Encryption in transit and at rest
- In transit: TLS to the database and third-party APIs. Flag `sslmode=disable`, `ssl: false` or `rejectUnauthorized: false` on production connections, and `http://` URLs for APIs that carry tokens.
- At rest: highly sensitive fields (tokens for third-party accounts, government IDs, secrets users give you) encrypted at the application level with a key stored outside the database. Use AES-GCM or libsodium, a random IV per value, never ECB or a static IV, never homemade crypto.
- Randomness: `crypto.randomBytes` / `crypto.randomUUID` / `crypto.getRandomValues` for tokens and IDs that must be unguessable, never `Math.random`.

## 6. PostgreSQL: least privilege and row-level security
- The application connects with a role that owns nothing it doesn't need: no superuser, no `CREATEROLE`, no DDL rights at runtime (migrations use a separate role).
- If the database is reachable from the client (Supabase, PostgREST, Hasura, Firebase-style setups): row-level security is **enabled** on every exposed table (`ALTER TABLE … ENABLE ROW LEVEL SECURITY`) with policies for each operation. A table without RLS, or a policy `USING (true)`, exposes all rows to anyone holding the public key. The service-role key must never reach the client.
- `SECURITY DEFINER` functions: they run with the owner's rights; check `search_path` is set and that they check the caller.
- Views exposed to clients bypass RLS unless created with `security_invoker = true` (PostgreSQL 15+).

## 7. Backups and exports
- Database dumps, CSV exports or seed files with real user data committed to the repo or written to public storage buckets.
- Export endpoints (CSV, PDF) that skip the access checks the normal list view has.

## 8. Sensitive fields in logs and errors
- Passwords, tokens, cookies, `Authorization` headers, full request bodies, card or ID numbers in logs, error trackers or analytics events. Check logger redaction settings and Sentry `beforeSend`.
- Sensitive values in URLs (`?token=`, `?password=`): they end up in server logs, browser history and `Referer` headers.
