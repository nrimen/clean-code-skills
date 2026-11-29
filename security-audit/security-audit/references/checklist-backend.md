# Backend checklist

The server is the trust boundary: everything that arrives in a request, a webhook, a socket message or a queue is attacker-controlled until validated.

## Contents
1. Input validation
2. Injection (SQL, NoSQL, command, template, path traversal)
3. SSRF
4. Unsafe deserialization and prototype pollution
5. Mass assignment
6. File uploads
7. Rate limiting and resource exhaustion
8. Unsafe regular expressions (ReDoS)
9. Error handling and information leakage
10. Logging
11. Real-time and IoT endpoints
12. Webhooks

## 1. Input validation
- Every route, server action and message handler should validate body, query, params and headers with a schema (Zod, Joi, Yup, Valibot, class-validator with `ValidationPipe({ whitelist: true })`, Fastify JSON schema) before use. TypeScript types are not validation: they vanish at runtime.
- Next.js server actions are public POST endpoints, callable directly with any arguments. Check that each one validates its input and checks authorization itself.
- A missing validator is a finding only if the unvalidated value reaches something that matters (a query, a file path, a permission decision, a price). Otherwise it's hardening.

## 2. Injection
- **SQL:** queries built with string concatenation or template literals (`` `SELECT … ${id}` ``, `"… WHERE id = " + id`), `knex.raw`, `sequelize.query`, Prisma `$queryRawUnsafe` / `$executeRawUnsafe`, TypeORM `query()`, `pg` `client.query` with interpolated text. Safe: parameterized queries (`$1`, `?`), Prisma `$queryRaw` tagged template, query builders with bound values. Identifiers (column or table names, `ORDER BY` direction) can't be parameterized: they need an allowlist.
- **NoSQL:** `req.body` passed straight into a MongoDB filter lets `{ "$ne": null }` bypass checks; `$where` runs JavaScript. Look for `find(req.body)`, `findOne({ email: req.body.email })` without casting to string.
- **Command:** `exec`, `execSync`, `spawn(…, { shell: true })` with any interpolated value. Safe: `execFile`/`spawn` with an argument array and no shell, and the value validated.
- **Template / code:** user input compiled as a template (`ejs.render(userString)`, `handlebars.compile(userString)`, `new Function`, `vm.runInNewContext` is not a sandbox).
- **Path traversal:** `fs.readFile`, `createReadStream`, `res.sendFile`, `res.download`, `path.join(base, userValue)` with a user value. Must resolve the path and check it still starts with the base directory, or use an ID-to-file mapping.
- **Header and log injection:** user values with `\r\n` placed in response headers, or written to logs that are parsed by other tools.

## 3. SSRF
- Server-side `fetch`, `axios`, `got`, `http.get` on a URL the user controls in whole or part (link previews, webhooks the user configures, image proxies, "import from URL", PDF/HTML renderers). Can reach `169.254.169.254` (cloud metadata), `localhost` admin ports and internal services.
- Fix: allowlist hosts, or resolve DNS and reject private, loopback and link-local ranges **after** resolution and on every redirect.

## 4. Unsafe deserialization and prototype pollution
- `node-serialize`, `serialize-javascript` output passed to `eval`, `js-yaml` `load` in v3 (use `safe load` / v4+), Python `pickle`, Java native serialization on untrusted data.
- Deep merge / `lodash.merge` / `Object.assign` of user JSON into objects: keys like `__proto__` or `constructor.prototype` pollute every object. Check merge helpers and query-string parsers with nested objects.

## 5. Mass assignment
- `Model.create(req.body)`, `update(…, req.body)`, `{ ...req.body }` spread into an ORM call, or a DTO without `whitelist`: the user can set `role`, `isAdmin`, `tenantId`, `price`, `emailVerified`. Fix: pick allowed fields explicitly or use a schema that strips unknown keys.

## 6. File uploads
- Size limits (`multer` `limits`, body-parser `limit`, Next.js `bodySizeLimit`), type checks on **content** (magic bytes), not only the extension or the client-sent `Content-Type`.
- Storage: never inside the web root with the original name; generate a name. SVG and HTML uploads served from the app's origin are stored XSS: serve them from another domain or with `Content-Disposition: attachment`.
- Archives (zip slip: entries with `../`), image processing libraries on untrusted input (keep them updated), and signed upload URLs that allow any content type or size.

## 7. Rate limiting and resource exhaustion
- Login, signup, password reset, OTP verification, and any endpoint that sends email or SMS or costs money (AI calls, paid APIs) need rate limits (`express-rate-limit`, `@fastify/rate-limit`, Nest `ThrottlerModule`, an edge limiter). Without them: credential stuffing, OTP brute force, cost abuse.
- Unbounded pagination (`?limit=1000000`), unbounded `IN (...)` lists, GraphQL without depth/complexity limits.

## 8. Unsafe regular expressions (ReDoS)
- Regexes with nested quantifiers (`(a+)+`, `(.*)*`, `(\w+\s?)*`) run on user input can block Node's event loop for seconds. `new RegExp(userInput)` also lets the user write the pattern. Fix: rewrite the regex, cap input length, or use a linear-time engine (`re2`).

## 9. Error handling and information leakage
- Stack traces, SQL errors, internal hostnames or file paths returned to the client (`res.status(500).json(err)`, `err.message` passed through, Express default handler with `NODE_ENV` not set to production).
- Different responses for "user not found" and "wrong password" on login or reset (account enumeration). Usually Low.

## 10. Logging
- Request bodies, headers (`Authorization`, `Cookie`), tokens, passwords, card data or personal data written to logs. Check logger config for redaction (`pino` `redact`, custom serializers) and error trackers (Sentry `beforeSend`).
- Security events not logged at all (failed logins, permission denials, admin actions) is hardening.

## 11. Real-time and IoT endpoints
- **WebSocket / Socket.IO:** is the connection authenticated during the handshake (token or session cookie verified), and is authorization checked on every message and room join, not only at connect? Check the `Origin` header on the upgrade request when auth uses cookies (cross-site WebSocket hijacking).
- **WebRTC signaling:** the signaling server decides who can join which room and receive which offers. Unauthenticated signaling lets anyone join a call or harvest IPs. Check TURN credentials: static credentials in client code are reusable by anyone.
- **MQTT:** broker ACLs per client and topic (no `#` subscriptions for devices), unique credentials per device, TLS. Server code that subscribes to wildcard topics and trusts the topic name for the device identity.
- **SSE / long polling:** same auth and per-message authorization questions.

## 12. Webhooks
- Every incoming webhook must verify a signature on the **raw** request body before parsing: Stripe `stripe.webhooks.constructEvent(rawBody, sig, secret)`, GitHub `X-Hub-Signature-256` with a constant-time compare, Svix headers, Slack signing secret. A JSON body parser that runs first breaks the signature check, and code often "fixes" that by skipping it.
- Replay protection: check the timestamp tolerance and make processing idempotent (store processed event IDs).
- Payment webhooks: don't trust amounts or status from the event alone; fetch the object from the provider's API or check it against your own order. Never grant access based on a client-side "payment succeeded" redirect.
