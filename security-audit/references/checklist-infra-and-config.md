# Infra and config checklist

Only judge what is in the repo. Cloud consoles, DNS, WAF rules and runtime environment variables are usually outside it: list them as coverage gaps.

## Contents
1. CORS
2. Debug and production modes
3. Docker
4. CI/CD (GitHub Actions and others)
5. Dependencies and supply chain
6. Deployment and hosting config

## 1. CORS
- `origin: '*'` (or `Access-Control-Allow-Origin: *`) is fine for truly public, unauthenticated APIs. It's a finding when the API uses auth that the browser can attach.
- **Origin reflection:** `origin: true`, a callback that returns `true` for any origin, or code that echoes `req.headers.origin` back, combined with `credentials: true`: any site can make authenticated requests and read the responses. High or Critical.
- Weak allowlists: `origin.endsWith('example.com')` matches `evilexample.com`; regexes without anchors; allowing `null` (sandboxed iframes and `file:` pages send it).
- CORS is not access control: it doesn't stop server-to-server requests or simple form posts. A finding about missing auth goes under the auth checklist, not here.

## 2. Debug and production modes
- `debug: true`, verbose error pages, GraphQL introspection and playgrounds, Swagger/OpenAPI UI, `/admin` or `/debug` routes, test-only auth bypasses (`if (process.env.SKIP_AUTH)`), seeded test users: check what is enabled when `NODE_ENV=production` and whether the default is safe if the variable is missing.
- Feature flags or env defaults that fail open (`const authEnabled = process.env.AUTH !== 'false'` is safe; `=== 'true'` fails open when unset).

## 3. Docker
- Runs as root: no `USER` instruction in the final stage. Medium if the container handles untrusted input.
- Secrets in layers: `COPY .env`, `ENV API_KEY=…`, `ARG` used for secrets (visible in `docker history`), `.dockerignore` missing `.env`, `.git` or key files. Multi-stage builds don't help if the secret was in an earlier stage that gets pushed.
- Base images: `latest` tags or unpinned images, very old base images; dev tools left in the runtime image.
- `docker-compose.yml`: databases and admin UIs bound to `0.0.0.0` (`ports: "5432:5432"` exposes them on the host's public interface; `127.0.0.1:5432:5432` doesn't), default passwords, `privileged: true`, Docker socket mounted.

## 4. CI/CD
- **Workflow injection (GitHub Actions):** `${{ github.event.issue.title }}`, `…pull_request.title`, `…pull_request.head.ref`, `…comment.body`, `…head_commit.message` and similar used directly inside a `run:` script. An attacker who opens an issue or PR runs shell commands in your CI. Fix: pass them through `env:` and quote the variable.
- `pull_request_target` or `workflow_run` workflows that check out and run the PR's code: they run with secrets and a write token.
- `permissions:` missing (defaults may be write-all) or `write-all`; prefer `contents: read` and widen per job.
- Third-party actions pinned to a tag or branch rather than a commit SHA, especially ones that receive secrets.
- Secrets echoed in logs, passed as command-line arguments, or written to artifacts.
- Same questions for GitLab CI, CircleCI, etc.: untrusted input in scripts, protected variables available to unprotected branches.

## 5. Dependencies and supply chain
- **Known CVEs:** reading the lockfile doesn't reveal advisories and the audit must stay offline. Record "dependency CVE check not run" in coverage gaps and recommend `npm audit`, `pnpm audit`, `yarn npm audit`, or Dependabot/Renovate. Flag only what you can see: a version you know is affected by a serious, well-known advisory, marked **Likely**.
- **Install scripts:** `preinstall`, `install`, `postinstall` in the project's own `package.json` that download or run remote code; unknown dependencies with install scripts.
- **Typosquatting and odd packages:** names one character away from popular ones, packages with very few downloads doing sensitive work, dependencies pulled from Git URLs or tarballs instead of the registry.
- **Lockfile integrity:** no lockfile, several lockfiles for different managers, `resolved` URLs pointing to an unexpected registry, CI using `npm install` instead of `npm ci`.
- Unmaintained critical dependencies (auth, crypto, parsers) are hardening unless there's a known vulnerability.

## 6. Deployment and hosting config
- `vercel.json`, `netlify.toml`, `next.config.*`, nginx/Caddy/HAProxy configs: security headers (see the frontend checklist), redirects that forward user-controlled hosts, directory listing, exposed `/.git` or `/.env`, rewrites that proxy to internal services.
- Public storage buckets referenced in config (`public-read` ACLs on uploads that hold private files).
- Preview or staging deployments using production secrets or production data without auth.
