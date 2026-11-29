#!/usr/bin/env bash
# Read-only: greps for risky sinks and insecure settings in web/Node/TypeScript
# code and its config. Modifies nothing and makes no network calls.
# Every hit is a LEAD to verify by hand, not a finding: most are false
# positives, and missing checks (auth, ownership, signatures) can't be grepped.
# Always exits 0 when the scan ran.

# shellcheck disable=SC2016 # the patterns contain literal $ and backticks on purpose
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: bash scan_dangerous_patterns.sh [path]

Scans <path> (default: .) for: code execution (eval, new Function), XSS sinks
(dangerouslySetInnerHTML, innerHTML, v-html...), javascript: URLs, postMessage
without origin checks, shell commands built from variables, SQL built by string
concatenation, NoSQL operator injection, file paths and URLs from the request,
TLS verification disabled, wildcard or reflected CORS, disabled CSRF, tokens in
localStorage/sessionStorage, JWT and cookie pitfalls, weak crypto, unsafe
deserialization, mass assignment, debug and source-map settings, Dockerfiles
running as root, GitHub Actions script injection and npm install scripts.

Environment:
  MAX_HITS=30   max lines printed per check

Uses ripgrep if installed, else grep. Requires: bash, grep/awk/find.
USAGE
}

case "${1:-}" in -h|--help) usage; exit 0 ;; esac
TARGET="${1:-.}"
[ -d "$TARGET" ] || { echo "ERROR: not a directory: $TARGET" >&2; usage >&2; exit 2; }
MAX_HITS="${MAX_HITS:-30}"

EXCLUDE_DIRS="node_modules .git dist build out .next .nuxt .svelte-kit .turbo .vercel .cache coverage vendor .venv venv __pycache__ .claude security-audits"

# search <i|-> <regex> [path] : prints path:line:text
if command -v rg >/dev/null 2>&1; then
  ENGINE="ripgrep"
  search() {
    local args=(--no-heading --line-number --color never --hidden --no-ignore --no-messages)
    [ "$1" = i ] && args+=(--ignore-case)
    local d
    for d in $EXCLUDE_DIRS; do args+=(--glob "!**/$d/**"); done
    args+=(--glob '!*.min.js' --glob '!*.map' --glob '!package-lock.json' --glob '!*.lock' --glob '!pnpm-lock.yaml' --glob '!*.md')
    rg "${args[@]}" -e "$2" -- "${3:-$TARGET}" || true
  }
else
  ENGINE="grep"
  search() {
    local args=(-rnIE)
    [ "$1" = i ] && args+=(-i)
    local d
    for d in $EXCLUDE_DIRS; do args+=("--exclude-dir=$d"); done
    args+=(--exclude='*.min.js' --exclude='*.map' --exclude='package-lock.json' --exclude='*.lock' --exclude='pnpm-lock.yaml' --exclude='*.md')
    grep "${args[@]}" -e "$2" -- "${3:-$TARGET}" 2>/dev/null || true
  }
fi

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

check() { # title flags regex [path]
  echo
  echo "--- $1"
  search "$2" "$3" "${4:-}" | limit
}

section() { echo; echo "== $1"; }

echo "== scan_dangerous_patterns: $TARGET (engine: $ENGINE)"
echo "Leads only. Trace each hit to its input before calling it a finding."

section "1. Code execution"
check "eval / new Function / string timers"  - '(^|[^.[:alnum:]_])eval[[:space:]]*\(|new[[:space:]]+Function[[:space:]]*\(|set(Timeout|Interval)[[:space:]]*\([[:space:]]*["'"'"'`]'
check "Node vm module (not a sandbox)"        - 'vm\.(runInNewContext|runInThisContext|runInContext|compileFunction)|new[[:space:]]+vm\.Script'

section "2. XSS and HTML sinks (frontend + server-rendered HTML)"
check "dangerouslySetInnerHTML / v-html / [innerHTML] / bypassSecurityTrust" - 'dangerouslySetInnerHTML|v-html=|\[innerHTML\]|bypassSecurityTrust'
check "innerHTML / outerHTML / insertAdjacentHTML / document.write" - '\.(innerHTML|outerHTML)[[:space:]]*\+?=[^=]|insertAdjacentHTML[[:space:]]*\(|document\.write(ln)?[[:space:]]*\('
check "Markdown rendered with raw HTML allowed" - 'html[[:space:]]*:[[:space:]]*true|rehype-raw|rehypeRaw|sanitize[[:space:]]*:[[:space:]]*false'
check "javascript: URLs"                     i 'href[[:space:]]*=[[:space:]]*["'"'"'{`]*[[:space:]]*javascript:|["'"'"'`]javascript:'
check "Navigation to a computed URL (check for open redirect / javascript:)" - '(window\.|document\.)?location(\.href)?[[:space:]]*=[^=]|location\.(assign|replace)[[:space:]]*\(|window\.open[[:space:]]*\('
check "Redirect parameters read from the URL" i '\.get[[:space:]]*\([[:space:]]*["'"'"'](next|redirect|redirect_?uri|return_?to|returnUrl|callback_?url|continue|dest)["'"'"']|(query|params|body)\.(next|redirect|redirect_?uri|return_?to|returnUrl|callback_?url|continue|dest)\b'

section "3. Cross-window messaging"
check "message listeners (must check event.origin)" - 'addEventListener[[:space:]]*\([[:space:]]*["'"'"']message["'"'"']|onmessage[[:space:]]*='
check "postMessage to any origin"            - 'postMessage[[:space:]]*\(.*,[[:space:]]*["'"'"']\*["'"'"']'

section "4. Command execution"
check "child_process with interpolation or shell: true" - '(exec|execSync|spawn|spawnSync|execFile|execFileSync)[[:space:]]*\([^)]*(\$\{|["'"'"'`][[:space:]]*\+|\+[[:space:]]*[A-Za-z_])|shell[[:space:]]*:[[:space:]]*true'

section "5. SQL and NoSQL injection"
check "Unsafe raw-query APIs"                - '\$(queryRawUnsafe|executeRawUnsafe)|knex\.raw[[:space:]]*\(|sequelize\.query[[:space:]]*\(|\.raw[[:space:]]*\([[:space:]]*`'
check "SQL built with template literals"     - '`[[:space:]]*(SELECT|INSERT[[:space:]]+INTO|UPDATE|DELETE[[:space:]]+FROM|WITH)[[:space:]][^`]*\$\{'
check "SQL built with string concatenation"  - '["'"'"'][[:space:]]*(SELECT|INSERT[[:space:]]+INTO|UPDATE|DELETE[[:space:]]+FROM)[[:space:]][^"'"'"']*["'"'"'][[:space:]]*\+|(WHERE|AND|OR|ORDER[[:space:]]+BY|LIMIT)[[:space:]][^"'"'"']*["'"'"'][[:space:]]*\+[[:space:]]*[A-Za-z_]'
check "NoSQL: \$where or request object as a filter" - '\$where|\.(find|findOne|findOneAndUpdate|updateOne|updateMany|deleteOne|deleteMany|countDocuments)[[:space:]]*\([[:space:]]*req\.(body|query|params)'

section "6. Files, URLs and regexes from the request"
check "File system / sendFile with request data (path traversal)" - '(readFile|readFileSync|createReadStream|writeFile|writeFileSync|unlink|sendFile|download|path\.(join|resolve))[[:space:]]*\([^)]*req\.(params|query|body|headers)'
check "Server-side fetch of a request-controlled URL (SSRF)" - '(fetch|axios(\.(get|post|put|request))?|got|request|http\.get|https\.get|needle|superagent\.get)[[:space:]]*\([[:space:]]*(req\.(query|body|params)|`?\$\{req\.)'
check "RegExp built from input (ReDoS / injection)" - 'new[[:space:]]+RegExp[[:space:]]*\([^)]*(req\.|params|query|input|search)'

section "7. Mass assignment and unsafe deserialization"
check "Request body passed whole to the database" - '(create|insert|update|upsert|save|findOneAndUpdate|updateOne|findByIdAndUpdate|build|merge)[[:space:]]*\([^)]*(req\.body\b[[:space:]]*[,)]|\.\.\.req\.body)|=[[:space:]]*\{[[:space:]]*\.\.\.req\.body'
check "Unsafe deserialization / deep merge of input" - 'node-serialize|unserialize[[:space:]]*\(|yaml\.load[[:space:]]*\(|pickle\.loads?|Marshal\.load|(_\.)?merge(With)?[[:space:]]*\([^)]*req\.(body|query)'

section "8. Transport, CORS and CSRF"
check "TLS verification disabled"            - 'rejectUnauthorized[[:space:]]*:[[:space:]]*false|NODE_TLS_REJECT_UNAUTHORIZED|strictSSL[[:space:]]*:[[:space:]]*false|sslmode=disable|insecureSkipVerify|verify[[:space:]]*=[[:space:]]*False'
check "CORS: wildcard, reflected or credentialed origin" - 'origin[[:space:]]*:[[:space:]]*(["'"'"']\*["'"'"']|true)|Access-Control-Allow-Origin["'"'"']?[[:space:]]*[,:][[:space:]]*["'"'"']\*|cors\(\)|credentials[[:space:]]*:[[:space:]]*true|req\.headers\.origin'
check "CSRF disabled or bypassed"            i 'csrf[[:space:]]*:[[:space:]]*false|csrf\(\)\.disable|disable[_-]?csrf|csrf_exempt|ignoreMethods|skipCsrf'
check "Security headers / CSP turned off"    - 'contentSecurityPolicy[[:space:]]*:[[:space:]]*false|frameguard[[:space:]]*:[[:space:]]*false|unsafe-inline|unsafe-eval'

section "9. Tokens, cookies and JWT"
check "Tokens or secrets in localStorage / sessionStorage" i '(localStorage|sessionStorage)\.setItem[[:space:]]*\([[:space:]]*["'"'"'`][^"'"'"'`]*(token|jwt|auth|session|secret|password|apikey|api_key|bearer|refresh|credential)'
check "Weak cookie flags"                    i '(httpOnly|secure)[[:space:]]*:[[:space:]]*false|sameSite[[:space:]]*:[[:space:]]*["'"'"']?none'
check "JWT decoded without verification / risky options" - 'jwt\.decode[[:space:]]*\(|jwtDecode[[:space:]]*\(|ignoreExpiration[[:space:]]*:[[:space:]]*true|algorithms[[:space:]]*:[[:space:]]*\[[^]]*["'"'"']none["'"'"']'
check "Hardcoded JWT/session secret"         i '(jwt\.sign|jwt\.verify)[[:space:]]*\([^)]*,[[:space:]]*["'"'"'][^"'"'"']+["'"'"']|(session|jwt|cookie)[_-]?secret["'"'"']?[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']+["'"'"']'

section "10. Crypto and randomness"
check "Weak hashes / ciphers"                - 'createHash[[:space:]]*\([[:space:]]*["'"'"'](md5|sha1)["'"'"']|createCipher[[:space:]]*\(|(des|rc4|aes-[0-9]+-ecb)["'"'"']'
check "Math.random near security values"     i 'Math\.random\(\).{0,60}(token|secret|password|otp|code|nonce|salt|key|id)|(token|secret|password|otp|nonce|salt)[^=]{0,30}=[^;]{0,40}Math\.random'

section "11. Debug and build config"
check "Debug / dev flags"                    - 'debug[[:space:]]*:[[:space:]]*true|DEBUG[[:space:]]*=[[:space:]]*(true|1|\*)|introspection[[:space:]]*:[[:space:]]*true|playground[[:space:]]*:[[:space:]]*true|SKIP_AUTH|DISABLE_AUTH|AUTH_DISABLED'
check "Production source maps"               - 'productionBrowserSourceMaps[[:space:]]*:[[:space:]]*true|sourcemap[[:space:]]*:[[:space:]]*(true|["'"'"']inline)|devtool[[:space:]]*:[[:space:]]*["'"'"'][a-z-]*source-map'
check "Third-party scripts without SRI (review each)" - '<script[^>]+src=["'"'"']https?://'

section "12. Docker"
dockerfiles=$(find "$TARGET" \( -name node_modules -o -name .git -o -name dist -o -name build -o -name .claude \) -prune -o -type f \( -name 'Dockerfile' -o -name 'Dockerfile.*' -o -name '*.dockerfile' \) -print 2>/dev/null || true)
echo
echo "--- Dockerfiles that run as root"
if [ -z "$dockerfiles" ]; then
  echo "  none (no Dockerfile found)"
else
  printf '%s\n' "$dockerfiles" | while IFS= read -r f; do
    last_user=$(awk 'toupper($1) == "USER" { u = $2 } END { print u }' "$f")
    case "$last_user" in
      "") echo "$f: no USER instruction, runs as root" ;;
      root|0|0:0|root:root) echo "$f: final USER is $last_user" ;;
    esac
  done | limit
fi
if [ -n "$dockerfiles" ]; then
  echo
  echo "--- Secrets or .env copied into images"
  printf '%s\n' "$dockerfiles" | while IFS= read -r f; do
    grep -nIEi '^[[:space:]]*(COPY|ADD)[[:space:]].*\.env|^[[:space:]]*(ENV|ARG)[[:space:]]+[A-Z0-9_]*(SECRET|PASSWORD|TOKEN|API_KEY|PRIVATE)[A-Z0-9_]*' "$f" 2>/dev/null | sed "s|^|$f:|" || true
  done | limit
fi
check "docker-compose ports on all interfaces" - '^[[:space:]]*-[[:space:]]*["'"'"']?[0-9]+:[0-9]+["'"'"']?[[:space:]]*$|privileged:[[:space:]]*true|/var/run/docker\.sock'

section "13. CI/CD"
if [ -d "$TARGET/.github/workflows" ]; then
  check "GitHub Actions: untrusted event data in expressions (script injection)" - '\$\{\{[[:space:]]*github\.(event\.(issue|pull_request|comment|review|review_comment|discussion|head_commit|commits|pages|workflow_run)[^}]*(title|body|message|name|ref|label|email)|head_ref)' "$TARGET/.github/workflows"
  check "GitHub Actions: privileged triggers and broad permissions" - 'pull_request_target|workflow_run|permissions:[[:space:]]*write-all|contents:[[:space:]]*write' "$TARGET/.github/workflows"
  check "GitHub Actions: third-party actions not pinned to a commit SHA" - 'uses:[[:space:]]*[^./][^@[:space:]]*@(v?[0-9][^[:space:]]*|main|master|latest)[[:space:]]*$' "$TARGET/.github/workflows"
else
  echo
  echo "--- GitHub Actions: no .github/workflows directory"
fi

section "14. npm install scripts"
pkgs=$(find "$TARGET" \( -name node_modules -o -name .git -o -name .claude \) -prune -o -type f -name package.json -print 2>/dev/null || true)
echo
echo "--- preinstall / install / postinstall / prepare scripts"
if [ -z "$pkgs" ]; then
  echo "  none (no package.json found)"
else
  printf '%s\n' "$pkgs" | while IFS= read -r f; do
    grep -nE '"(preinstall|install|postinstall|prepare)"[[:space:]]*:' "$f" 2>/dev/null | sed "s|^|$f:|" || true
  done | limit
fi

exit 0
