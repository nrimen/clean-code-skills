# clean-code-skills

Six agent skills that help engineers, and the AI assistants coding with them, write clean code and check it afterwards.

- **Write it right:** `clean-principles-first` and `solid-first` guide the assistant *while* it writes or changes code.
- **Check it:** `clean-principles-audit` and `solid-audit` read your code *afterwards* and write a report with `file:line` evidence and concrete fixes.
- **Review it:** `code-review` reviews a branch before merge for bugs, security holes and quality issues, runs your linters and tests, and writes a severity-ranked report.
- **Secure it:** `security-audit` maps the attack surface and audits the code for exploitable security issues, with evidence, an attack scenario and a fix for each finding.

The audits and the review are read-only for your source code: they never edit, commit or push. The only file they write is the report.

## What's inside

| Skill | Type | What it does | Security Badge
|---|---|---|---|
| [`clean-principles-first`](clean-principles-first/SKILL.md) | Guide | Applies DRY, KISS, YAGNI, Single Responsibility and Separation of Concerns before and during any coding work |[![Security: A — Skills Directory](https://www.skillsdirectory.com/api/skills/nrimen-clean-principles-first/badge)](https://www.skillsdirectory.com/skills/nrimen-clean-principles-first)|
| [`clean-principles-audit`](clean_principles-audit/SKILL.md) | Audit | Reports, for each of those 5 principles, whether the code respects it (✅ ⚠️ ❌ ➖) with evidence and fixes |[![Security: A — Skills Directory](https://www.skillsdirectory.com/api/skills/nrimen-clean-principles-audit/badge)](https://www.skillsdirectory.com/skills/nrimen-clean-principles-audit)|
| [`solid-first`](solid-first/SKILL.md) | Guide | Applies the 5 SOLID principles when designing or changing structure: modules, interfaces, integrations, new variants |[![Security: A — Skills Directory](https://www.skillsdirectory.com/api/skills/nrimen-solid-first/badge)](https://www.skillsdirectory.com/skills/nrimen-solid-first)|
| [`solid-audit`](solid-audit/SKILL.md) | Audit | Reports, for each SOLID principle, whether the design respects it, including "over-applied" abstractions |[![Security: A — Skills Directory](https://www.skillsdirectory.com/api/skills/nrimen-solid-audit/badge)](https://www.skillsdirectory.com/skills/nrimen-solid-audit)|
| [`code-review`](code-review/SKILL.md) | Review | Reviews the current branch (or the files you name) for bugs, security, error handling, performance and tests; runs the project's own checks; ranks findings 🔴 Critical to ⚪ Nit |[![Security: A — Skills Directory](https://www.skillsdirectory.com/api/skills/nrimen-code-review/badge)](https://www.skillsdirectory.com/skills/nrimen-code-review)|
| [`security-audit`](security-audit/SKILL.md) | Audit | Audits a branch, folder or whole repo for security issues (injection, XSS, auth and access control, secrets, CORS, webhooks, CI and Docker config) with evidence and fixes, ranked 🔴 Critical to ⚪ Info | |

## Which skill should I use?

| I want to… | Use |
|---|---|
| Have the assistant write simple, non-duplicated, well-layered code | `clean-principles-first` |
| Have the assistant design a new module, service or integration cleanly | `solid-first` (plus `pclean-rinciples-first`) |
| Know if my code is DRY, simple, not over-engineered, well separated | `clean-principles-audit` |
| Know if my design is extensible, testable and loosely coupled | `solid-audit` |
| Know if my branch is ready to merge: bugs, security holes, missing tests | `code-review` |
| Know if my app is safe before a release: attack surface, secrets, auth, injection, config | `security-audit` |

A typical flow: the `-first` skills shape the code as it is written, `code-review` checks the branch before merging, and the `-audit` skills check the design in depth.

## The principles

**Principles skills** (`principles-first`, `principles-audit`)

| Principle | In one line |
|---|---|
| DRY | Don't repeat knowledge or logic |
| KISS | Keep it simple |
| YAGNI | Build only what the request needs |
| SRP | One reason to change per unit |
| SoC | Keep UI, business logic, data and config in separate layers |

**SOLID skills** (`solid-first`, `solid-audit`)

| Principle | In one line |
|---|---|
| S: Single Responsibility | One reason to change per module |
| O: Open/Closed | New variants mean adding code, not editing many places |
| L: Liskov Substitution | Every implementation honors its contract |
| I: Interface Segregation | Clients depend only on what they use |
| D: Dependency Inversion | Business logic depends on abstractions; infrastructure plugs in from outside |

Both families stay pragmatic: they include rules against over-applying the principles (no interface for a single implementation, no strategy pattern for one case), and they adapt to the language and paradigm in use.

## Install and use (Claude Code)

Clone the repo once, then install each skill with one line from your project root. Each skill is self-contained, so install only the ones you need.

```bash
git clone https://github.com/nrimen/clean-code-skills.git clean-code-skills
```

| Skill | Install (one line) | How to use it |
|---|---|---|
| `clean-principles-first` | `mkdir -p .claude/skills && cp -r clean-code-skills/clean-principles-first .claude/skills/` | Loads on its own before the assistant writes code. Just ask for the change: *"Add a reset-password endpoint."* |
| `clean-principles-audit` | `mkdir -p .claude/skills && cp -r clean-code-skills/clean-principles-audit .claude/skills/` | Ask for it: *"Audit this branch against DRY, KISS and YAGNI."* |
| `solid-first` | `mkdir -p .claude/skills && cp -r clean-code-skills/solid-first .claude/skills/` | Loads on its own when the assistant designs or restructures code: *"Add Stripe as a new payment provider."* |
| `solid-audit` | `mkdir -p .claude/skills && cp -r clean-code-skills/solid-audit .claude/skills/` | Ask for it: *"Is my code SOLID? Check the services folder."* |
| `code-review` | `mkdir -p .claude/skills && cp -r clean-code-skills/code-review .claude/skills/` | Ask for it: *"Review my branch"* or *"Is this ready to merge?"*, or type `/code-review`. It runs your configured linters and tests (check mode only). |
| `security-audit` | `mkdir -p .claude/skills && cp -r clean-code-skills/security-audit .claude/skills/` | Ask for it: *"Run a security audit before the release"* or *"Is this API safe?"*, or type `/security-audit`. It stays offline: no live testing, no `npm audit`. |

To make a skill available in all your projects instead, use `~/.claude/skills/` in place of `.claude/skills/`. You can also call a skill by name, for example `/solid-audit`, instead of describing the task.

The audits run on the scope you name. If you don't name one, they use the current branch compared with its base.

### Other tools

Any assistant that supports the `SKILL.md` format works the same way: copy the skill folders into its skills directory.

## Reports

| Skill | Report written to |
|---|---|
| `clean-principles-audit` | `clean-principles-audits/<scope>-<date>.md` |
| `solid-audit` | `solid-audits/<scope>-<date>.md` |
| `code-review` | `code-reviews/<branch>-<date>.md` |
| `security-audit` | `security-audits/<scope>-<date>.md` |

Reports go to the repo root unless your project already has a reports folder. If you don't want them committed, add those folders to `.gitignore`.

**How to read them**

- Each audit gives a verdict per principle: ✅ respected, ⚠️ partially, ❌ not respected, ➖ not applicable.
- A finding marked `[blocking]` causes wrong behavior today, forces the next change to be made in several places, or makes the code untestable without editing it.
- `solid-audit` also flags `[over-applied]` findings: abstractions that add complexity without a real need.
- Every finding points to a `file:line` and explains why it matters. No evidence, no finding.
- Each report ends with the top 3 fixes to make first.
- `code-review` uses its own scale: a merge verdict (✅ Ready · ⚠️ After fixes · ⛔ Not ready) and findings ranked 🔴 Critical, 🟠 Major, 🟡 Minor, ⚪ Nit, ❓ Question. It reports only what the change introduces or makes worse.
- `security-audit` gives a risk posture (🔴 Critical · 🟠 High · 🟡 Moderate · 🟢 Low risk) and ranks findings 🔴 Critical, 🟠 High, 🟡 Medium, 🔵 Low, ⚪ Info, each marked Confirmed or Likely and tagged with OWASP Top 10 and CWE. Secrets are always masked in the report.


## Before and after

Audits of a real feature from a production app (project details removed): first on the code as it was written, then again after reworking it with the skills and the audit's findings.

### principles-audit

| Principle | Before | After |
|---|---|---|
| DRY | ❌ 5 | ✅ 0 |
| KISS | ⚠️ 3 | ✅ 0 |
| YAGNI | ⚠️ 4 | ✅ 0 |
| Single Responsibility | ⚠️ 3 | ⚠️ 1 |
| Separation of Concerns | ⚠️ 2 | ⚠️ 1 |

- **Before:** the same knowledge was written in several places (three decoders for one token format, two readers for the same state), and one UI component had grown into a second feature.
- **After:** each lookup and naming rule exists once, migration leftovers are gone, and one module owns each external API. Two small, non-blocking issues remain.

### solid-audit

| Principle | Before | After |
|---|---|---|
| S: Single Responsibility | ⚠️ 2 | ⚠️ 1 |
| O: Open/Closed | ⚠️ 2 | ✅ 0 |
| L: Liskov Substitution | ⚠️ 1 | ✅ 0 |
| I: Interface Segregation | ⚠️ 2 | ✅ 0 |
| D: Dependency Inversion | ❌ 3 (+1 over-applied) | ⚠️ 1 |

- **Before:** modules reached into each other's state, two modules imported each other, and one provider made raw HTTP calls.
- **After:** dependencies point one way and a lint rule enforces it. Identity is passed in from the app's entry point instead of being looked up.

### What a finding looks like

Every finding gives the exact place and a fix. An example with fictional names:

> **Single Responsibility: ⚠️ Partially**
> - **`src/api/http.ts:56-58`**: `apiFetch` turns every 403 into "You aren't allowed to edit your profile". That wording was written for the profile page, when `apiFetch` only served profile calls. It now also serves the orders list, so a 403 there shows a profile error. The module has two reasons to change: the transport rules and one screen's copy. **Fix:** keep `apiFetch` generic and let it throw an error that carries `status`. Let the profile screen add its own wording when it sees a 403.

*One project, one run, not a benchmark. The audits are judgment, so results vary.*


## Good to know

- **Single Responsibility appears in both families.** If you run `principles-audit` and `solid-audit` on the same code, expect some overlap on SRP.
- **Some logic is duplicated between skills on purpose** (scope detection, verdict definitions). Each skill must work on its own when copied alone, so they don't share files.
- **`code-review` vs `security-audit`.** `code-review` catches security holes in one change before merge. `security-audit` goes deeper on security alone: it maps every entry point of the app, checks secrets in git history, auth, access control and deployment config, and is meant for pre-release or periodic checks.
- **`code-review` vs the audits.** `code-review` asks "does this change work, and is it safe?". The audits ask "is the design clean, principle by principle?". They complement each other, and `code-review` sends principle-by-principle questions to the audits.

## Repository layout

```text
clean-code-skills/
├── README.md
├── LICENSE
├── CONTRIBUTING.md
├── .gitattributes
├── code-review/
│   ├── SKILL.md
│   ├── scripts/detect_context.sh
│   ├── assets/report-template.md
│   └── references/
│       ├── review-checklist.md
│       └── languages/   (JS/TS, Python, Go, Java/Kotlin, Rust, shell/config)
├── clean_principles-first/
│   └── SKILL.md
├── clean_principles-audit/
│   └── SKILL.md
├── solid-first/
│   └── SKILL.md
├── solid-audit/
│   └── SKILL.md
└── security-audit/
    ├── SKILL.md
    ├── scripts/   (list_attack_surface.sh, scan_secrets.sh, scan_dangerous_patterns.sh)
    ├── assets/report-template.md
    └── references/   (5 checklists, severity rubric, OWASP/CWE mapping)
```

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
