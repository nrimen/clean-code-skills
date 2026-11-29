# OWASP and CWE mapping

Tag every finding with one OWASP Top 10 (2021) category and the most specific CWE that fits, in this form: `A03:2021 · CWE-89`. Add an ASVS chapter only when it helps the reader find the matching requirement (`ASVS V5`). Pick the tag that matches the root cause, not the symptom: an IDOR that leaks data is `A01`, not `A02`.

## OWASP Top 10 (2021)

| ID | Category |
|---|---|
| A01 | Broken Access Control |
| A02 | Cryptographic Failures |
| A03 | Injection (includes XSS) |
| A04 | Insecure Design |
| A05 | Security Misconfiguration |
| A06 | Vulnerable and Outdated Components |
| A07 | Identification and Authentication Failures |
| A08 | Software and Data Integrity Failures |
| A09 | Security Logging and Monitoring Failures |
| A10 | Server-Side Request Forgery |

ASVS 4.0 chapters used below: V2 Authentication, V3 Session Management, V4 Access Control, V5 Validation, Sanitization and Encoding, V6 Stored Cryptography, V7 Error Handling and Logging, V8 Data Protection, V9 Communication, V10 Malicious Code, V12 Files and Resources, V13 API and Web Service, V14 Configuration.

## Frontend (`checklist-frontend.md`)

| Issue | OWASP | ASVS | CWE |
|---|---|---|---|
| XSS through HTML sinks or markdown | A03 | V5 | CWE-79 |
| `javascript:` / `data:` URL injection | A03 | V5 | CWE-79 |
| `message` handler without origin check | A01 | V13 | CWE-346 |
| Tokens in `localStorage` / `sessionStorage` | A04 | V3 | CWE-922 |
| Secrets in the client bundle | A05 | V14 | CWE-798 |
| Open redirect | A01 | V5 | CWE-601 |
| Missing or weak CSP | A05 | V14 | CWE-693 |
| Third-party script without SRI | A08 | V14 | CWE-353 |
| Production source maps | A05 | V14 | CWE-540 |
| Clickjacking | A05 | V14 | CWE-1021 |
| Over-broad extension permissions | A04 | V14 | CWE-250 |

## Backend (`checklist-backend.md`)

| Issue | OWASP | ASVS | CWE |
|---|---|---|---|
| Missing input validation reaching a sink | A03 | V5 | CWE-20 |
| SQL injection | A03 | V5 | CWE-89 |
| NoSQL injection | A03 | V5 | CWE-943 |
| Command injection | A03 | V5 | CWE-78 |
| Template / code injection | A03 | V5 | CWE-1336 (template), CWE-94 (code) |
| Path traversal, zip slip | A01 | V12 | CWE-22 |
| Header / log injection | A03 | V5 | CWE-113 (header), CWE-117 (log) |
| SSRF | A10 | V12 | CWE-918 |
| Unsafe deserialization | A08 | V5 | CWE-502 |
| Prototype pollution | A08 | V5 | CWE-1321 |
| Mass assignment | A04 | V5 | CWE-915 |
| Unrestricted file upload | A04 | V12 | CWE-434 |
| Missing rate limiting | A04 | V2 / V13 | CWE-307 (auth attempts), CWE-770 (other resources) |
| ReDoS | A04 | V5 | CWE-1333 |
| Error details returned to the client | A05 | V7 | CWE-209 |
| Sensitive data in logs | A09 | V7 | CWE-532 |
| Security events not logged | A09 | V7 | CWE-778 |
| Unauthenticated WebSocket / signaling / MQTT | A07 | V13 | CWE-306 |
| Cross-site WebSocket hijacking | A01 | V13 | CWE-1385 |
| Webhook without signature verification | A08 | V13 | CWE-347 |
| Webhook replay | A08 | V13 | CWE-294 |

## Auth and session (`checklist-auth-session.md`)

| Issue | OWASP | ASVS | CWE |
|---|---|---|---|
| Weak or unsalted password hashing | A02 | V2 | CWE-916 |
| Default or seeded credentials | A07 | V2 | CWE-1392 |
| JWT not verified, `alg: none`, algorithm confusion | A02 | V3 | CWE-347 |
| JWT/session without expiry or revocation | A07 | V3 | CWE-613 |
| Hardcoded or weak JWT/session secret | A02 | V6 | CWE-798 (hardcoded), CWE-521 (weak) |
| Cookie without `HttpOnly` | A05 | V3 | CWE-1004 |
| Cookie without `Secure` | A05 | V3 | CWE-614 |
| Cookie with `SameSite=None` and no CSRF defense | A01 | V3 | CWE-1275 |
| Session fixation | A07 | V3 | CWE-384 |
| CSRF | A01 | V4 | CWE-352 |
| OAuth `state` missing or unchecked | A07 | V3 | CWE-352 |
| OAuth `redirect_uri` not strict | A01 | V3 | CWE-601 |
| Missing authentication on a route | A07 | V4 | CWE-306 |
| IDOR | A01 | V4 | CWE-639 |
| Missing authorization check | A01 | V4 | CWE-862 |
| Wrong authorization logic | A01 | V4 | CWE-863 |
| Authorization only on the client | A04 | V4 | CWE-602 |
| Tenant ID taken from the request / cross-tenant access | A01 | V4 | CWE-639 |
| Weak randomness for tokens | A02 | V6 | CWE-338 |
| Weak password reset flow | A07 | V2 | CWE-640 |

## Data and secrets (`checklist-data-and-secrets.md`)

| Issue | OWASP | ASVS | CWE |
|---|---|---|---|
| Hardcoded credentials | A07 | V2 / V6 | CWE-798 |
| `.env` or key file tracked in git | A05 | V14 | CWE-538 |
| Secret in git history | A05 | V14 | CWE-538 |
| PII exposed by an API or export | A01 | V8 | CWE-359 |
| More data returned than needed | A01 | V8 | CWE-213 |
| Cleartext transmission | A02 | V9 | CWE-319 |
| TLS verification disabled | A02 | V9 | CWE-295 |
| Broken or homemade crypto, static IV | A02 | V6 | CWE-327 (algorithm), CWE-329 (IV) |
| Sensitive data stored unencrypted | A02 | V6 / V8 | CWE-312 |
| Over-privileged database role | A05 | V14 | CWE-250 |
| Table exposed without row-level security | A01 | V4 | CWE-284 |
| Sensitive data in URLs | A04 | V8 | CWE-598 |

## Infra and config (`checklist-infra-and-config.md`)

| Issue | OWASP | ASVS | CWE |
|---|---|---|---|
| CORS reflection / wildcard with credentials | A05 | V14 | CWE-942 |
| Debug mode, introspection, test bypass in production | A05 | V14 | CWE-489 |
| Config that fails open when unset | A05 | V14 | CWE-636 |
| Container running as root | A05 | V14 | CWE-250 |
| Secrets baked into an image | A05 | V14 | CWE-538 |
| Service bound to a public interface | A05 | V14 | CWE-668 |
| CI workflow injection | A03 | V10 | CWE-78 |
| `pull_request_target` running untrusted code, unpinned actions | A08 | V10 | CWE-829 |
| Over-broad CI token permissions | A05 | V14 | CWE-250 |
| Dependency with a known vulnerability | A06 | V14 | CWE-1395 |
| Suspicious package, install script, typosquat | A08 | V10 | CWE-506 |
| Missing or inconsistent lockfile, code fetched without integrity | A08 | V14 | CWE-494 |
| Exposed `/.git`, `/.env` or directory listing | A05 | V14 | CWE-538 |
