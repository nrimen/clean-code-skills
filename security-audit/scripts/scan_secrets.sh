#!/usr/bin/env bash
# Read-only: looks for committed secrets in the working tree and in recent git
# history. Prints masked LEADS (first 4 chars + ***), never full values.
# Modifies nothing and makes no network calls. Matches are leads, not findings:
# verify each one by hand. Always exits 0 when the scan ran.

set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: bash scan_secrets.sh [path]

Scans <path> (default: .) for:
  - known key and token formats (AWS, Stripe, GitHub, Slack, Google, OpenAI/
    Anthropic-style, JWTs), private key blocks and credentialed connection strings
  - generic secret assignments (password=, api_key:, client_secret=...) with a
    high-entropy, non-placeholder value
  - .env and key files tracked by git, and variable names set in them
  - secrets added in recent git history, including deleted files

Environment:
  MAX_HITS=30         max lines printed per check
  MAX_COMMITS=500     how many commits of history to scan (0 = skip history)

Uses ripgrep if installed, else grep. Requires: bash, grep/awk/find, git (optional).
USAGE
}

case "${1:-}" in -h|--help) usage; exit 0 ;; esac
TARGET="${1:-.}"
[ -d "$TARGET" ] || { echo "ERROR: not a directory: $TARGET" >&2; usage >&2; exit 2; }
MAX_HITS="${MAX_HITS:-30}"
MAX_COMMITS="${MAX_COMMITS:-500}"

EXCLUDE_DIRS="node_modules .git dist build out .next .nuxt .svelte-kit .turbo .vercel .cache coverage vendor .venv venv __pycache__ .claude security-audits"

# search <i|-> <regex> : prints path:line:match (only the matching part)
if command -v rg >/dev/null 2>&1; then
  ENGINE="ripgrep"
  search() {
    local args=(--no-heading --line-number --only-matching --color never --hidden --no-ignore --no-messages)
    [ "$1" = i ] && args+=(--ignore-case)
    local d
    for d in $EXCLUDE_DIRS; do args+=(--glob "!**/$d/**"); done
    args+=(--glob '!*.min.js' --glob '!*.map' --glob '!package-lock.json' --glob '!*.lock' --glob '!pnpm-lock.yaml')
    rg "${args[@]}" -e "$2" -- "$TARGET" || true
  }
else
  ENGINE="grep"
  search() {
    local args=(-rnoIE)
    [ "$1" = i ] && args+=(-i)
    local d
    for d in $EXCLUDE_DIRS; do args+=("--exclude-dir=$d"); done
    args+=(--exclude='*.min.js' --exclude='*.map' --exclude='package-lock.json' --exclude='*.lock' --exclude='pnpm-lock.yaml')
    grep "${args[@]}" -e "$2" -- "$TARGET" 2>/dev/null || true
  }
fi

# Shared awk helpers: masking, entropy, placeholder detection.
AWK_LIB='
function entropy(s,   n, i, c, cnt, h, k, p) {
  n = length(s); if (n == 0) return 0
  split("", cnt)
  for (i = 1; i <= n; i++) { c = substr(s, i, 1); cnt[c]++ }
  h = 0
  for (k in cnt) { p = cnt[k] / n; h -= p * log(p) / log(2) }
  return h
}
function placeholder(v,   l) {
  l = tolower(v)
  return (l ~ /change.?me|example|placeholder|your[_-]|xxx|dummy|sample|fake|redacted|<|>|\$\{|\{\{|process\.env|import\.meta|os\.environ|getenv|^\*+$/)
}
function kv_value(m,   v) {
  v = m
  sub(/^[^=:]*[=:][ \t]*/, "", v)
  gsub(/["'"'"' ]/, "", v)
  return v
}
function mask(type, m,   v, pre) {
  if (type == "key") return "(key material not shown)"
  if (type == "url") {
    v = m; sub(/:[^:@]*@$/, ":***@", v); return v
  }
  if (type == "kv") v = kv_value(m); else v = m
  pre = ""
  if (type == "kv") { pre = m; sub(/[ \t]*[=:].*/, "", pre); pre = pre "=" }
  return pre substr(v, 1, 4) "***"
}
'

print_hits() { # reads path:line:match lines; args: type
  awk -v type="$1" -v max="$MAX_HITS" "$AWK_LIB"'
    {
      i1 = index($0, ":"); rest = substr($0, i1 + 1); i2 = index(rest, ":")
      if (i1 == 0 || i2 == 0) next
      loc = substr($0, 1, i1 + i2 - 1); m = substr(rest, i2 + 1)
      if (type == "kv") {
        v = kv_value(m)
        if (length(v) < 8 || placeholder(v) || entropy(v) < 2.5) next
      }
      if (type == "token" && placeholder(m)) next
      n++
      if (n <= max) printf "  %s  %s\n", loc, mask(type, m)
    }
    END {
      if (n == 0) print "  none"
      else if (n > max) printf "  ... %d more (raise MAX_HITS to see them)\n", n - max
    }'
}

check() { # title type flags regex
  echo
  echo "--- $1"
  search "$3" "$4" | print_hits "$2"
}

echo "== scan_secrets: $TARGET (engine: $ENGINE)"
echo "Leads only. Verify each hit; never copy unmasked values into a report."

echo
echo "== 1. Known secret formats in the working tree"
check "AWS access key ID"                token -  '(AKIA|ASIA)[0-9A-Z]{16}'
check "AWS secret access key"            kv    i  'aws.{0,20}secret.{0,20}[=:][[:space:]]*["'"'"']?[A-Za-z0-9/+]{40}'
check "Stripe live secret/restricted key" token - '(sk|rk)_live_[0-9A-Za-z]{16,}'
check "Stripe test key (low risk)"       token -  '(sk|rk)_test_[0-9A-Za-z]{16,}'
check "Stripe webhook signing secret"    token -  'whsec_[0-9A-Za-z]{16,}'
check "GitHub token"                     token -  '(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,}'
check "Slack token"                      token -  'xox[abposr]-[A-Za-z0-9-]{10,}'
check "Google API key"                   token -  'AIza[0-9A-Za-z_-]{35}'
check "OpenAI/Anthropic-style API key"   token -  'sk-(proj-|ant-[a-z0-9]+-)?[A-Za-z0-9_-]{20,}'
check "JSON Web Token"                   token -  'eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}'
check "Private key block"                key   -  '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'
check "Connection string with password"  url   -  '(postgres(ql)?|mysql|mariadb|mongodb(\+srv)?|redis|rediss|amqps?)://[^:/@[:space:]"'"'"']+:[^@[:space:]"'"'"']+@'

echo
echo "== 2. Generic secret assignments (high-entropy, non-placeholder values)"
check "password / secret / api key / token assignments" kv i \
  '(password|passwd|pwd|secret|api[_-]?key|apikey|access[_-]?token|auth[_-]?token|client[_-]?secret|private[_-]?key|signing[_-]?key)["'"'"']?[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"'[:space:]]{8,}["'"'"']'

if ! git -C "$TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo
  echo "== 3-4. Git checks skipped: $TARGET is not inside a git repository"
  exit 0
fi

ROOT=$(git -C "$TARGET" rev-parse --show-toplevel)
SENSITIVE_FILES='(^|/)(\.env(\.[^/]*)?|[^/]*\.(pem|key|p12|pfx|jks|keystore|ppk)|id_(rsa|dsa|ecdsa|ed25519)|credentials(\.json)?|service[-_]account[^/]*\.json|\.npmrc|\.pypirc|\.netrc|\.htpasswd)$'
NOT_SECRET='\.(example|sample|template|dist|defaults)$|(^|/)\.env\.(example|sample|template|dist)$|\.pub$'

echo
echo "== 3. Sensitive files tracked by git (repo: $ROOT)"
tracked=$(git -C "$ROOT" ls-files | grep -E "$SENSITIVE_FILES" | grep -vE "$NOT_SECRET" || true)
if [ -z "$tracked" ]; then
  echo "  none"
else
  printf '%s\n' "$tracked" | awk -v max="$MAX_HITS" 'NR <= max { print "  " $0 } END { if (NR > max) printf "  ... %d more\n", NR - max }'
  echo
  echo "--- Variables set in tracked .env files (names only, values hidden)"
  envfiles=$(printf '%s\n' "$tracked" | grep -E '(^|/)\.env' || true)
  if [ -z "$envfiles" ]; then
    echo "  none"
  else
    printf '%s\n' "$envfiles" | while IFS= read -r f; do
      awk -v f="$f" -F= '/^[[:space:]]*(export[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*=/ {
        name = $1; sub(/^[[:space:]]*(export[[:space:]]+)?/, "", name)
        val = substr($0, index($0, "=") + 1); gsub(/["'"'"' ]/, "", val)
        if (val != "") printf "  %s:%d  %s=***\n", f, NR, name
      }' "$ROOT/$f" 2>/dev/null || true
    done
  fi
fi

echo
echo "--- Is .env ignored by .gitignore?"
if git -C "$ROOT" check-ignore -q --no-index .env 2>/dev/null; then
  echo "  yes"
else
  echo "  no: add .env, .env.* (except .env.example) to .gitignore"
fi

echo
if [ "$MAX_COMMITS" = "0" ]; then
  echo "== 4. Git history skipped (MAX_COMMITS=0)"
  exit 0
fi
echo "== 4. Git history (last $MAX_COMMITS commits, all branches)"
echo "A secret that was ever committed must be rotated, even if it was deleted later."

echo
echo "--- Sensitive files deleted from the tree (still in history)"
deleted=$(git -C "$ROOT" log --all -n "$MAX_COMMITS" --diff-filter=D --name-only --pretty=format:'@%h' 2>/dev/null \
  | awk -v re="$SENSITIVE_FILES" -v nre="$NOT_SECRET" '/^@/ { c = substr($0, 2); next } $0 != "" && $0 ~ re && $0 !~ nre { print "  " c "  " $0 }' || true)
[ -n "$deleted" ] && printf '%s\n' "$deleted" | awk -v max="$MAX_HITS" 'NR <= max { print } END { if (NR > max) printf "  ... %d more\n", NR - max }' || echo "  none"

echo
echo "--- Known secret formats added in past commits"
git -C "$ROOT" log --all -n "$MAX_COMMITS" -p --no-color --unified=0 --no-ext-diff --pretty=format:'@@@COMMIT %h' 2>/dev/null \
  | awk -v max="$MAX_HITS" "$AWK_LIB"'
    BEGIN {
      np = 0
      t[++np] = "token"; n[np] = "AWS access key ID";      r[np] = "(AKIA|ASIA)[0-9A-Z]{16}"
      t[++np] = "token"; n[np] = "Stripe live key";        r[np] = "(sk|rk)_live_[0-9A-Za-z]{16,}"
      t[++np] = "token"; n[np] = "Stripe webhook secret";  r[np] = "whsec_[0-9A-Za-z]{16,}"
      t[++np] = "token"; n[np] = "GitHub token";           r[np] = "(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,}"
      t[++np] = "token"; n[np] = "Slack token";            r[np] = "xox[abposr]-[A-Za-z0-9-]{10,}"
      t[++np] = "token"; n[np] = "Google API key";         r[np] = "AIza[0-9A-Za-z_-]{35}"
      t[++np] = "token"; n[np] = "OpenAI/Anthropic-style key"; r[np] = "sk-(proj-|ant-[a-z0-9]+-)?[A-Za-z0-9_-]{20,}"
      t[++np] = "key";   n[np] = "Private key block";      r[np] = "-----BEGIN ([A-Z]+ )?PRIVATE KEY-----"
      t[++np] = "url";   n[np] = "Connection string with password"; r[np] = "(postgres(ql)?|mysql|mariadb|mongodb(\\+srv)?|redis|rediss|amqps?)://[^:/@ \t\"'"'"']+:[^@ \t\"'"'"']+@"
    }
    /^@@@COMMIT / { commit = $2; next }
    /^\+\+\+ / { file = $2; sub(/^b\//, "", file); next }
    /^\+/ {
      for (i = 1; i <= np; i++) {
        if (match($0, r[i])) {
          if (t[i] == "token" && placeholder(substr($0, RSTART, RLENGTH))) continue
          key = commit SUBSEP file SUBSEP i
          if (key in seen) continue
          seen[key] = 1; hits++
          if (hits <= max) printf "  %s  %s  %s  %s\n", commit, file, n[i], mask(t[i], substr($0, RSTART, RLENGTH))
        }
      }
    }
    END {
      if (hits == 0) print "  none"
      else if (hits > max) printf "  ... %d more (raise MAX_HITS to see them)\n", hits - max
    }' || true

exit 0
