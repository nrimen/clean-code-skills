#!/usr/bin/env bash
# Read-only: maps the attack surface of a web/Node/TypeScript project: stack,
# routes and API handlers, server actions, forms and uploads, webhooks,
# real-time endpoints, third-party scripts, env variables and deployment/CI
# config. Modifies nothing and makes no network calls. Always exits 0 when the
# scan ran. The list is a starting map: confirm each entry point by reading it.

set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: bash list_attack_surface.sh [path]

Lists, for <path> (default: .):
  1. stack (frameworks and security-relevant packages from package.json)
  2. Next.js route handlers, API routes, middleware and server actions
  3. Express / Fastify / Koa / Hono routes and NestJS controllers
  4. forms and file uploads
  5. webhook handlers
  6. WebSocket / Socket.IO / WebRTC / MQTT / SSE endpoints
  7. third-party scripts
  8. environment variables (names only) and client-exposed ones
  9. deployment and CI config files

Environment:
  MAX_HITS=40   max lines printed per list

Uses ripgrep if installed, else grep. Requires: bash, grep/awk/find/sort.
USAGE
}

case "${1:-}" in -h|--help) usage; exit 0 ;; esac
TARGET="${1:-.}"
[ -d "$TARGET" ] || { echo "ERROR: not a directory: $TARGET" >&2; usage >&2; exit 2; }
MAX_HITS="${MAX_HITS:-40}"

EXCLUDE_DIRS="node_modules .git dist build out .next .nuxt .svelte-kit .turbo .vercel .cache coverage vendor .venv venv __pycache__ .claude security-audits"
CODE_GLOBS="js jsx ts tsx mjs cjs vue svelte html"

# search <i|-|o> <regex> : prints path:line:text (o = only the matching part)
if command -v rg >/dev/null 2>&1; then
  ENGINE="ripgrep"
  search() {
    local args=(--no-heading --line-number --color never --hidden --no-ignore --no-messages)
    [ "$1" = i ] && args+=(--ignore-case)
    [ "$1" = o ] && args+=(--only-matching)
    local d g
    for d in $EXCLUDE_DIRS; do args+=(--glob "!**/$d/**"); done
    for g in $CODE_GLOBS; do args+=(--glob "*.$g"); done
    args+=(--glob '!*.min.js' --glob '!*.d.ts')
    rg "${args[@]}" -e "$2" -- "$TARGET" || true
  }
else
  ENGINE="grep"
  search() {
    local args=(-rnIE)
    [ "$1" = i ] && args+=(-i)
    [ "$1" = o ] && args+=(-o)
    local d g
    for d in $EXCLUDE_DIRS; do args+=("--exclude-dir=$d"); done
    for g in $CODE_GLOBS; do args+=("--include=*.$g"); done
    args+=(--exclude='*.min.js' --exclude='*.d.ts')
    grep "${args[@]}" -e "$2" -- "$TARGET" 2>/dev/null || true
  }
fi

# find_files <find -path/-name expression...> : prunes excluded dirs
find_files() {
  local prune=() d
  for d in $EXCLUDE_DIRS; do prune+=(-name "$d" -o); done
  unset 'prune[${#prune[@]}-1]'
  find "$TARGET" \( "${prune[@]}" \) -prune -o -type f \( "$@" \) -print 2>/dev/null | sort || true
}

# Masks secrets in printed source lines, trims long lines and caps the count.
LIMIT_AWK=$(cat <<'AWK'
function maskline(s,   out, seg, low, k, n, v, val) {
  out = ""
  while (match(s, /:\/\/[^:\/@ "']+:[^@ "']+@/)) {
    seg = substr(s, RSTART, RLENGTH); k = index(substr(seg, 4), ":") + 3
    out = out substr(s, 1, RSTART - 1) substr(seg, 1, k) "***@"; s = substr(s, RSTART + RLENGTH)
  }
  s = out s; out = ""
  while (match(s, /(sk_live_|rk_live_|sk_test_|whsec_|ghp_|gho_|ghu_|ghs_|ghr_|github_pat_|xox[abposr]-|AKIA|ASIA|AIza|sk-proj-|sk-ant-)[A-Za-z0-9_-]+/)) {
    out = out substr(s, 1, RSTART - 1) substr(s, RSTART, 4) "***"; s = substr(s, RSTART + RLENGTH)
  }
  s = out s; out = ""
  for (;;) {
    low = tolower(s)
    if (!match(low, /(secret|password|passwd|token|api_?key|apikey|private_?key)["']?[ \t]*[:=][ \t]*["'][^"']+["']/)) break
    seg = substr(s, RSTART, RLENGTH); k = RSTART; n = RLENGTH
    match(seg, /[:=][ \t]*["']/); v = RSTART + RLENGTH
    val = substr(seg, v, length(seg) - v)
    if (length(val) >= 5) seg = substr(seg, 1, v - 1) substr(val, 1, 4) "***" substr(seg, length(seg))
    out = out substr(s, 1, k - 1) seg
    s = substr(s, k + n)
  }
  return out s
}

{
  $0 = maskline($0); gsub(/[ \t]+/, " ")
  if (length($0) > 220) $0 = substr($0, 1, 217) "..."
  n++; if (n <= max) print "  " $0
}
END { if (n == 0) print "  none"; else if (n > max) printf "  ... %d more (raise MAX_HITS to see them)\n", n - max }
AWK
)
limit() { awk -v max="$MAX_HITS" "$LIMIT_AWK"; }

list() { echo; echo "--- $1"; search "$2" "$3" | limit; }
section() { echo; echo "== $1"; }

echo "== list_attack_surface: $TARGET (engine: $ENGINE)"

section "1. Stack"
pkgs=$(find_files -name package.json)
if [ -z "$pkgs" ]; then
  echo "  no package.json found"
else
  printf '%s\n' "$pkgs" | while IFS= read -r f; do
    found=$(grep -oE '"(next|react|vue|nuxt|svelte|@sveltejs/kit|@angular/core|vite|express|fastify|koa|hono|@nestjs/core|@trpc/server|graphql|apollo-server[a-z-]*|@apollo/server|pg|postgres|mysql2|mongoose|mongodb|prisma|@prisma/client|drizzle-orm|typeorm|sequelize|knex|@supabase/supabase-js|firebase|firebase-admin|redis|ioredis|socket\.io|ws|mqtt|stripe|next-auth|@auth/core|passport|jsonwebtoken|jose|keycloak-js|oidc-client-ts|bcrypt|bcryptjs|argon2|helmet|cors|csurf|csrf-csrf|express-rate-limit|@fastify/rate-limit|@nestjs/throttler|zod|joi|yup|valibot|class-validator|dompurify|isomorphic-dompurify|sanitize-html|marked|markdown-it|multer|busboy|formidable|@aws-sdk/client-s3|axios|got|node-fetch)"[[:space:]]*:[[:space:]]*"[^"]*"' "$f" 2>/dev/null | tr -d '"' | tr '\n' ' ' || true)
    echo "  $f: ${found:-no notable packages}"
  done
fi
for f in pnpm-lock.yaml yarn.lock package-lock.json bun.lockb bun.lock; do
  [ -f "$TARGET/$f" ] && echo "  lockfile: $f"
done
true

section "2. Next.js entry points"
echo
echo "--- Route handlers (app/**/route.*) and API routes (pages/api/**)"
find_files -path '*/app/*' -name 'route.*' -o -path '*/pages/api/*' | limit
echo
echo "--- Middleware"
find_files -name 'middleware.ts' -o -name 'middleware.js' | limit
list "Server actions (\"use server\": public POST endpoints)" - '^[[:space:]]*["'"'"']use server["'"'"']'

section "3. Server routes (Express / Fastify / Koa / Hono / NestJS)"
list "Route definitions" - '(app|router|api|server|fastify|route|r)\.(get|post|put|patch|delete|all|options|head)[[:space:]]*\([[:space:]]*["'"'"'`/]'
list "Mounted routers and middleware" - '(app|router|server)\.(use|register|route)[[:space:]]*\([[:space:]]*["'"'"'`/]'
list "NestJS controllers and handlers" - '@(Controller|Get|Post|Put|Patch|Delete|All|MessagePattern|EventPattern)[[:space:]]*\('
list "tRPC / GraphQL" - '(publicProcedure|protectedProcedure|router\(\{)|(typeDefs|resolvers)[[:space:]]*[=:]|@(Resolver|Query|Mutation)\('

section "4. Forms and file uploads"
list "Forms" - '<form[[:space:]>]|onSubmit[[:space:]]*='
list "File uploads" i 'multer|busboy|formidable|multipart|type=["'"'"']file["'"'"']|upload(File|s)?[[:space:]]*\(|createPresignedPost|getSignedUrl|PutObjectCommand'

section "5. Webhooks"
echo
echo "--- Files with \"webhook\" in their path"
find_files -ipath '*webhook*' | limit
list "Webhook handlers and signature checks in code" i 'webhook|constructEvent|x-hub-signature|svix|x-signature|x-slack-signature'

section "6. Real-time endpoints"
list "WebSocket / Socket.IO / WebRTC / MQTT / SSE" - 'new[[:space:]]+WebSocket(Server)?[[:space:]]*\(|socket\.io|io\.on[[:space:]]*\(|\.on\([[:space:]]*["'"'"']connection["'"'"']|RTCPeerConnection|mqtt\.connect|new[[:space:]]+EventSource|text/event-stream|handleUpgrade'

section "7. Third-party scripts"
list "External <script src> and next/script" - '<script[^>]+src=["'"'"']https?://|from[[:space:]]+["'"'"']next/script["'"'"']|<Script[[:space:]]'
list "Dynamically injected scripts" - 'createElement\([[:space:]]*["'"'"']script["'"'"']'

section "8. Environment variables (names only)"
envnames=$(search o '(process\.env\.[A-Za-z_][A-Za-z0-9_]*|process\.env\[["'"'"'][A-Za-z_][A-Za-z0-9_]*|import\.meta\.env\.[A-Za-z_][A-Za-z0-9_]*)' \
  | sed -E 's/.*(process\.env\.|process\.env\[["'"'"']|import\.meta\.env\.)//' | sort | uniq -c | sort -rn || true)
echo
echo "--- Variables read by the code (count, name)"
printf '%s\n' "$envnames" | awk 'NF' | limit
echo
echo "--- Client-exposed variables whose name looks secret (check the bundle)"
printf '%s\n' "$envnames" | awk 'NF { print $2 }' \
  | grep -E '^(NEXT_PUBLIC_|VITE_|REACT_APP_|PUBLIC_|EXPO_PUBLIC_|NUXT_PUBLIC_|GATSBY_)' \
  | grep -Ei 'SECRET|PRIVATE|PASSWORD|PASSWD|SERVICE_ROLE|ADMIN|TOKEN|API_KEY|APIKEY|DATABASE|DB_' | limit || true
echo
echo "--- .env files present (contents not shown)"
find_files -name '.env' -o -name '.env.*' | limit

section "9. Deployment and CI config"
find_files -name 'Dockerfile' -o -name 'Dockerfile.*' -o -name 'docker-compose*.y*ml' -o -name 'compose.y*ml' \
  -o -name 'vercel.json' -o -name 'netlify.toml' -o -name 'next.config.*' -o -name 'vite.config.*' \
  -o -name 'nginx*.conf' -o -name 'Caddyfile' -o -name 'haproxy*.cfg' -o -name 'serverless.y*ml' \
  -o -name '.gitlab-ci.yml' -o -name 'manifest.json' -o -path '*/.github/workflows/*' | limit

exit 0
