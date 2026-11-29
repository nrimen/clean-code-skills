# Frontend checklist

Browser code is fully visible to the attacker: they can read it, change it and replay any request it makes. Treat every check done only in the browser as a convenience, never as security.

## Contents
1. XSS and HTML injection
2. URL and navigation injection
3. Cross-window messaging
4. Tokens and data in browser storage
5. Secrets in the client bundle
6. Open redirects
7. CSP and security headers
8. Third-party scripts
9. Source maps and debug output
10. Clickjacking
11. Browser extensions

## 1. XSS and HTML injection
- `dangerouslySetInnerHTML`, `innerHTML`, `outerHTML`, `insertAdjacentHTML`, `document.write`, Vue `v-html`, Angular `[innerHTML]` / `bypassSecurityTrust*`: trace the value back. Safe only if it is a constant or passed through a sanitizer (DOMPurify or equivalent) **at render time**, with a config that doesn't re-allow `<script>`, event handlers or `javascript:` URLs.
- Markdown and rich text: renderers that allow raw HTML (`marked` without sanitizing, `markdown-it` with `html: true`, `rehype-raw`) turn user content into HTML.
- Template strings concatenated into HTML on the server (SSR, emails, PDF generators) are the same sink.
- React escapes text children by default. An XSS finding in React almost always involves one of the sinks above, a URL attribute (section 2), or server-rendered HTML.
- Evidence to collect: where the value comes from (API field, URL, user profile), who can set it, and where it renders.

## 2. URL and navigation injection
- `href={value}`, `src={value}`, `window.location = value`, `window.open(value)`, `<iframe src>` with user-controlled values: a `javascript:` or `data:` URL executes script. Check for a scheme allowlist (`https:`, `mailto:`), not a blocklist.
- `new URL(value, base)` with an absolute user value ignores the base.

## 3. Cross-window messaging
- `window.addEventListener('message', …)` handlers must check `event.origin` against an exact allowlist (not `includes` or `endsWith` on a string) before trusting `event.data`.
- `postMessage(data, '*')` sends data to whatever page is in that window. Flag it when the data is sensitive (tokens, user data).

## 4. Tokens and data in browser storage
- Access/refresh tokens, session IDs or API keys in `localStorage`/`sessionStorage` are readable by any script on the origin, so any XSS steals them. Severity depends on the XSS surface and token lifetime: a long-lived refresh token in `localStorage` is worse than a 5-minute access token in memory.
- Personal data cached in storage persists after logout on shared devices. Check that logout clears it.
- Not a finding by itself: a short-lived access token in memory, or a SPA without a backend that must hold its token somewhere. Then note the residual risk and check that XSS defenses (CSP, no unsafe sinks) are strong.

## 5. Secrets in the client bundle
- Anything prefixed `NEXT_PUBLIC_`, `VITE_`, `REACT_APP_`, `PUBLIC_`, `EXPO_PUBLIC_`, or injected with `define` / `DefinePlugin`, ends up in the shipped JS. Flag names that look secret: `SECRET`, `PRIVATE`, `PASSWORD`, `SERVICE_ROLE`, `ADMIN`, server-side API keys (Stripe `sk_`, database URLs).
- Public-by-design keys are fine: Stripe `pk_`, Firebase web config, Supabase anon key (only safe with row-level security, see the data checklist), map keys restricted by referrer.
- Server-only modules imported into client code (Next.js: a `"use client"` file importing a module that reads secrets; no `server-only` guard).

## 6. Open redirects
- `?next=`, `?redirect=`, `?returnTo=`, `?url=` read and passed to `router.push`, `window.location` or a server `redirect()`. Must be a relative path (starts with `/` but not `//` or `/\`), or match an exact allowlist.
- Severity rises when the redirect is part of a login or OAuth flow (token or code leakage).

## 7. CSP and security headers
- Content-Security-Policy: absent, or present with `'unsafe-inline'` / `'unsafe-eval'` in `script-src`, or `*` / `https:` as a script source, gives little protection. With no XSS sink found, a missing CSP is **hardening**, not a finding.
- Other headers: `Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`. Look where the project sets them: `next.config.*` `headers()`, `middleware.ts`, `helmet()`, `vercel.json`, `netlify.toml`, nginx config. If they are set outside the repo, list it as a coverage gap.

## 8. Third-party scripts
- `<script src="https://…">` from CDNs without `integrity` (SRI) and `crossorigin`: a compromised CDN runs code on your origin. Analytics, chat and tag-manager scripts get full access to the page, including tokens in storage.
- `next/script` and dynamically injected scripts: same question. Who controls the URL?

## 9. Source maps and debug output
- Production source maps: `productionBrowserSourceMaps: true` (Next.js), `build.sourcemap: true` (Vite), `devtool: 'source-map'` (webpack) published with the site expose the original source and comments. Usually Low unless the source contains secrets or hidden endpoints.
- `console.log` of tokens or personal data in production paths.

## 10. Clickjacking
- Pages with sensitive one-click actions (delete, transfer, change email, approve) need `frame-ancestors 'none'` or `'self'` in CSP, or `X-Frame-Options: DENY`. Without such actions, it is hardening.

## 11. Browser extensions (if present)
- `manifest.json`: `permissions` and `host_permissions` broader than the features need (`<all_urls>`, `tabs`, `cookies`, `webRequest`).
- Content scripts that pass page data to extension pages with HTML sinks; `runtime.onMessage` / `onMessageExternal` handlers that trust any sender; `externally_connectable` too broad.
- Long-lived tokens in `chrome.storage.local` persist on disk; prefer `chrome.storage.session` for short-lived secrets.
