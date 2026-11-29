# Security Audit — `<scope>`

**Date:** YYYY-MM-DD · **Scope:** <branch vs `<base>` @ `<short-merge-base-sha>` / folder / whole repo>, <N> code files · **Stack:** <languages, frameworks, database, hosting>

## Executive summary

<3 to 5 lines: what the application is, the most serious problem in one sentence, what an attacker could realistically do today, and the one thing to fix first.>

**Risk posture:** <🔴 Critical risk | 🟠 High risk | 🟡 Moderate risk | 🟢 Low risk>
<!-- Posture follows the worst Confirmed finding: any Critical → 🔴, any High → 🟠, any Medium → 🟡, otherwise 🟢. A Likely finding raises it by at most one level below its severity. -->

| 🔴 Critical | 🟠 High | 🟡 Medium | 🔵 Low | ⚪ Info |
|:-:|:-:|:-:|:-:|:-:|
| 0 | 0 | 0 | 0 | 0 |

| Area | Verdict | Findings |
|---|---|---|
| Frontend | ✅/⚠️/❌/➖ | n |
| Backend | ... | n |
| Auth and session | ... | n |
| Data and secrets | ... | n |
| Infra and config | ... | n |

<!-- ✅ no findings · ⚠️ only Medium/Low/Info · ❌ at least one Critical or High · ➖ not applicable (one line why, e.g. "no backend in this repo") -->

## Scope and methodology

- **Audited:** <paths, branch or commit range>
- **Entry points:** <routes/endpoints, server actions, forms, uploads, webhooks, sockets, counted or listed briefly>
- **Trust boundaries:** <browser ↔ API, API ↔ database, API ↔ third parties, tenant ↔ tenant, user ↔ admin>
- **Method:** attack-surface mapping (`list_attack_surface.sh`), automated leads (`scan_secrets.sh`, `scan_dangerous_patterns.sh`, all hits verified by hand), manual review against the frontend / backend / auth-session / data-and-secrets / infra-and-config checklists. Severity per the severity rubric; tags per OWASP Top 10 (2021) and CWE.
- **Read-only:** no file was modified, no dependency installed, no external host contacted, no live system tested.

## Coverage gaps

<What was NOT reviewed and why, so a short report isn't read as "secure". For example: dependency CVEs (no network: run `npm audit`), infrastructure and runtime config outside the repo, the backend API this frontend calls, generated code, files skipped for size. Write "None." only if nothing was skipped.>

## Findings

| ID | Title | Severity | Confidence | Category | Where | Tag | Location |
|---|---|---|---|---|---|---|---|
| C1 | <short title> | 🔴 Critical | Confirmed | Backend | App code | A03:2021 · CWE-89 | `src/api/users.ts:41-47` |
| H1 | ... | 🟠 High | Likely | Auth and session | Config | ... | ... |

<!-- ID prefix by severity: C, H, M, L, I. "Where" is one of: App code, Dependency, Config. Write "None." under the heading if there are no findings. -->

## Detailed findings

### C1. <Short title>

**Severity:** 🔴 Critical · **Confidence:** Confirmed · **Where:** App code · **Tag:** A03:2021 · CWE-89 · **Effort:** S
**Location:** `path/to/file.ts:41-47` (`functionName`)

**Description:** <What is wrong, in two or three sentences.>

**Evidence:**
```ts
// path/to/file.ts:41-47 (excerpt; secrets masked)
<the few lines that show the problem>
```

**Attack scenario:** <Who the attacker is (anonymous, any user, another tenant), what they send, and what happens, step by step. No working exploit payloads.>

**Impact:** <What they gain: data read or changed, accounts taken over, money, availability.>

**Remediation:**
```ts
// minimal fix
<the smallest change that closes the hole>
```
<One or two sentences on anything else needed: rotate a secret, add a test, check other call sites.>

<!-- Effort: S (under an hour), M (under a day), L (more, or needs a design change). For a Likely finding, add: **Unverified link:** <what you couldn't see>. -->

### H1. …

## Hardening recommendations

<Missing good practices with no attack path today. One line each with location and the suggested change. Not counted as findings. "None." if empty.>

- `next.config.ts`: no `Content-Security-Policy` header. No XSS sink was found, so this is defense in depth: add a CSP with `script-src 'self'`.

## Needs verification

<Suspicions you couldn't back with evidence from the code, and what would confirm or clear each one. "None." if empty.>

- `src/server/upload.ts:12`: uploads go to a storage bucket configured outside the repo. If the bucket allows public reads, uploaded documents are exposed. Check the bucket policy.

## Positive observations

<One to three specific things done well, so they are kept. "None." if nothing stands out.>

- All database access goes through parameterized queries in `src/db/` (verified in N query sites).

## Prioritized remediation plan

<Quick wins first: high severity × low effort at the top. Group findings fixed by the same change.>

1. **Now (quick wins):** <e.g. rotate the leaked key (C1), add the ownership check (H1)>
2. **This sprint:** <...>
3. **Later / hardening:** <...>

---
*Scripts run:* `list_attack_surface.sh`, `scan_secrets.sh`, `scan_dangerous_patterns.sh` (<N> leads, <M> confirmed) · *Files reviewed in depth:* <list or count> · *Skipped:* <list or "none">
