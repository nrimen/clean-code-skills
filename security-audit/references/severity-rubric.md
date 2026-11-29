# Severity rubric

Severity answers one question: if nobody fixes this, how bad is the realistic worst case? Combine three things:
- **Exploitability:** how easy is the attack? Remote and unauthenticated, or does it need an account, a specific role, user interaction, or a position on the network?
- **Impact:** what does the attacker get? Full takeover, other users' data, one user's data, a nuisance?
- **Privileges required:** none (anyone on the internet), any registered user, an admin, someone with server access?

Rate the issue as it stands in this code, not in the worst code you can imagine. When unsure between two levels, pick the lower one and say why in the finding.

## Levels

### 🔴 Critical
Remote attacker with no privileges, or any registered user, reliably gets full compromise: code execution, admin or full-account takeover, or read/write access to most users' data. No user interaction needed.
- SQL injection on an unauthenticated endpoint that reaches the users table.
- A live production secret (cloud credentials, payment secret key, database password) committed to the repository.

### 🟠 High
Serious impact with a realistic path, but limited by one factor: it needs a normal account, user interaction, or it exposes one user or tenant at a time.
- IDOR: any logged-in user can read another user's invoices by changing the ID in the URL.
- Stored XSS in a field other users view, where session tokens are in `localStorage`.

### 🟡 Medium
Real weakness with limited impact, or a significant impact that needs several conditions to line up.
- Missing rate limiting on login (credential stuffing possible, but passwords are hashed and MFA exists).
- Open redirect after login that could be used in phishing, with no token leakage.

### 🔵 Low
Minor information leak or a weakness that only helps an attacker who already has another foothold.
- Stack traces returned in API error responses.
- Account enumeration through different "user not found" and "wrong password" messages.

### ⚪ Info
No direct security impact, worth knowing. Use sparingly; most of these belong under hardening recommendations instead.
- A security-relevant dependency several major versions behind, with no known vulnerability.
- A security header set to a weaker but still valid value.

## Adjusting for mitigations

Downgrade by **one level** for each mitigation that is confirmed in the code or config and actually blocks the realistic attack path, and say which one in the finding:
- a strict CSP without `unsafe-inline` reduces stored XSS;
- `SameSite=Strict` cookies reduce CSRF;
- a network boundary visible in the repo (an internal-only service in `docker-compose` with no exposed port) reduces SSRF or unauthenticated internal endpoints;
- the vulnerable code only runs for admins.

Don't downgrade for mitigations you can't see ("there's probably a WAF"). Mention them under *Needs verification* instead. A mitigation that only makes the attack harder, not impossible, doesn't lower the level by itself.

Never downgrade a committed live secret because the repository is private: forks, clones, CI logs and future access changes all keep it.

## Confidence is separate

Severity is about impact if the issue is real; confidence (**Confirmed** / **Likely**) is about how sure you are that it is real. A Likely Critical is still Critical: say what link you couldn't verify.
