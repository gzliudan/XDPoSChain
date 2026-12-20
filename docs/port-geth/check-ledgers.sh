#!/usr/bin/env bash
set -uo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$repo_root"

DEV_UPGRADE_REPO=${DEV_UPGRADE_REPO:-/home/me/XDPoSChain}
DEV_UPGRADE_BRANCH=${DEV_UPGRADE_BRANCH:-dev-upgrade}
XDC_GETH_AUDIT_REPO=${XDC_GETH_AUDIT_REPO:-/home/me/xdc-geth-audit}
XDC_GETH_AUDIT_BRANCH=${XDC_GETH_AUDIT_BRANCH:-main}
GETH_REPO=${GETH_REPO:-/home/me/geth}
GETH_BASELINE=8f1cb1550562e2066276b9b815af025758e03926

export LC_ALL=C
ledger=docs/port-geth/dev-upgrade-ledger.md
triage=docs/port-geth/triage.md
tasks=docs/port-geth/tasks.md

bad=0
fail() {
  echo "$*" >&2
  bad=1
}

# dev-upgrade ledger coverage: every non-merge commit reachable from dev-upgrade
# that is not an ancestor of the geth v1.17.11 baseline.
git -C "$DEV_UPGRADE_REPO" rev-parse --verify "${DEV_UPGRADE_BRANCH}^{commit}" >/dev/null || {
  echo "dev-upgrade branch $DEV_UPGRADE_BRANCH not found in $DEV_UPGRADE_REPO" >&2
  exit 1
}
git -C "$GETH_REPO" cat-file -e "${GETH_BASELINE}^{commit}" || {
  echo "geth baseline $GETH_BASELINE not found in $GETH_REPO" >&2
  exit 1
}
universe_file=$(mktemp)
ledger_file=$(mktemp)
trap 'rm -f "$universe_file" "$ledger_file"' EXIT
comm -23 \
  <(git -C "$DEV_UPGRADE_REPO" rev-list --no-merges "$DEV_UPGRADE_BRANCH" | sort) \
  <(git -C "$GETH_REPO" rev-list "$GETH_BASELINE" | sort) > "$universe_file"
grep -oE '^- [0-9]{4}-[0-9]{2}-[0-9]{2} `[0-9a-f]{40}`' "$ledger" | grep -oE '[0-9a-f]{40}' | sort > "$ledger_file"
diff "$universe_file" "$ledger_file" || fail "ledger commit set differs from the live dev-upgrade head (see diff above)"
expected=$(wc -l < "$universe_file")
actual=$(grep -cE '^- [0-9]{4}-[0-9]{2}-[0-9]{2} `[0-9a-f]{40}` (A:U[0-9]{2}-[0-9]{3}|B:(POLICY|STACK)|M:(UPSTREAM|META)) — .+$' "$ledger")
if [ "$expected" -ne "$actual" ]; then
  fail "ledger entry count mismatch: expected $expected, have $actual"
fi
dups=$(grep -oE '^- [0-9]{4}-[0-9]{2}-[0-9]{2} `[0-9a-f]{40}`' "$ledger" | grep -oE '[0-9a-f]{40}' | sort | uniq -d)
if [ -n "$dups" ]; then
  fail "duplicate ledger entries: $dups"
fi
for id in $(grep -oE 'A:U[0-9]{2}-[0-9]{3}' "$ledger" | sed 's/^A://' | sort -u); do
  if ! grep -qE "^\| $id " "$tasks"; then
    fail "missing task $id"
  fi
done
# xdc-geth-audit triage classification coverage
git -C "$XDC_GETH_AUDIT_REPO" rev-parse --verify "${XDC_GETH_AUDIT_BRANCH}^{commit}" >/dev/null || {
  echo "audit branch $XDC_GETH_AUDIT_BRANCH not found in $XDC_GETH_AUDIT_REPO" >&2
  exit 1
}
expected_triage=$(git -C "$XDC_GETH_AUDIT_REPO" rev-list "$GETH_BASELINE..$XDC_GETH_AUDIT_BRANCH" | wc -l)
triage_count=$(grep -cE '^- [0-9]{2}-[0-9]{2} `[0-9a-f]+` (A:(DEV|XDC)|B:(XGA|STACK|POLICY)|C:(CAND|REJECT)|M:(UPSTREAM|META)) — .+$' "$triage" || true)
if [ "$triage_count" -ne "$expected_triage" ]; then
  fail "triage classified entry count mismatch: expected $expected_triage, have $triage_count"
fi
unclassified=$(grep -E '^- [0-9]{2}-[0-9]{2} `' "$triage" | grep -vcE '^- [0-9]{2}-[0-9]{2} `[0-9a-f]+` (A:(DEV|XDC)|B:(XGA|STACK|POLICY)|C:(CAND|REJECT)|M:(UPSTREAM|META)) — .+$' || true)
if [ "$unclassified" -ne 0 ]; then
  fail "triage has $unclassified unclassified entries"
fi
for h in $(grep -E '^- [0-9]{2}-[0-9]{2} `[0-9a-f]+`' "$triage" | sed -E 's/^- [0-9]{2}-[0-9]{2} `([0-9a-f]+)`.*/\1/'); do
  if ! git -C "$XDC_GETH_AUDIT_REPO" cat-file -e "${h}^{commit}" 2>/dev/null; then
    fail "unresolved $h"
  fi
done

# ledger head/totals, A-row section traceability, triage set/totals/section-3 rows, plan anchors
python3 - "$ledger" "$triage" "$tasks" "$DEV_UPGRADE_REPO" "$DEV_UPGRADE_BRANCH" "$XDC_GETH_AUDIT_REPO" "$XDC_GETH_AUDIT_BRANCH" "$GETH_BASELINE" "$GETH_REPO" <<'PY' || fail "ledger and triage checks failed"
import datetime, glob, os, re, subprocess, sys
ledger, triage, tasks, dev_repo, dev_branch, audit_repo, audit_branch, geth_baseline, geth_repo = sys.argv[1:10]
bad = False

def run(args):
    r = subprocess.run(args, capture_output=True, text=True)
    if r.returncode != 0:
        print(f'command failed ({r.returncode}): {" ".join(args)}', file=sys.stderr)
        if r.stderr:
            sys.stderr.write(r.stderr if r.stderr.endswith('\n') else r.stderr + '\n')
        sys.exit(1)
    return r.stdout

ledger_text = open(ledger, encoding='utf-8').read()
triage_text = open(triage, encoding='utf-8').read()
plan_text = open('docs/port-geth/plan.md', encoding='utf-8').read()

# (1) recorded coverage head must equal the live dev-upgrade head
m = re.search(r'^- Ledger coverage head at this revision: `([0-9a-f]{40})`$', ledger_text, re.M)
live = run(['git', '-C', dev_repo, 'rev-parse', dev_branch]).strip()
if not m:
    print('ledger coverage head line missing'); bad = True
elif m.group(1) != live:
    print(f'ledger coverage head mismatch: recorded {m.group(1)}, live {live}'); bad = True

# (1b) the forkid golden window since dc3af6b835 must stay free of fork-input changes
touched = run(['git', '-C', dev_repo, 'rev-list', f'dc3af6b83574a18aba3bcf85ccf1b0f4d54d3015..{dev_branch}', '--', 'params', 'genesis', 'core/forkid']).strip()
if touched:
    print(f'dev-upgrade commits after dc3af6b835 touch params/genesis/core/forkid: {touched.splitlines()}'); bad = True

# (2) ledger totals line must match the rows
ledger_rows = []
ledger_dates = []
for line in ledger_text.split('\n'):
    mm = re.match(r'^- ([0-9]{4}-[0-9]{2}-[0-9]{2}) `([0-9a-f]{40})` (\S+) — .+$', line)
    if mm:
        ledger_rows.append((mm.group(2), mm.group(3)))
        ledger_dates.append((mm.group(2), mm.group(1)))
counts = {}
for _, code in ledger_rows:
    counts[code] = counts.get(code, 0) + 1
mt = re.search(r'^Current classification totals [^:]*: (.*?) \(total (\d+)\)\.$', ledger_text, re.M)
if not mt:
    print('ledger totals line missing'); bad = True
else:
    recorded = {k: int(v) for k, v in re.findall(r'`([^`]+)` (\d+)', mt.group(1))}
    if any(recorded.get(k, 0) != counts.get(k, 0) for k in set(recorded) | set(counts)):
        print(f'ledger totals mismatch: recorded {recorded}, computed {counts}'); bad = True
    if int(mt.group(2)) != len(ledger_rows):
        print(f'ledger total count mismatch: recorded {mt.group(2)}, rows {len(ledger_rows)}'); bad = True

# (2b) ledger-size mentions in plan.md and ledger section 1 must match live counts
inc_commits = set(run(['git', '-C', dev_repo, 'rev-list', '--no-merges', f'a7d7b9b19f972025fd0f25aef59be8f31cb00468..{dev_branch}']).split())
row_hashes = [h for h, _ in ledger_rows]
expected_total = len(ledger_rows)
expected_inc = sum(1 for h in row_hashes if h in inc_commits)
expected_pre = expected_total - expected_inc
prose = plan_text + '\n' + ledger_text.split('## 2.')[0]
for label, pat, expected in (
    ('total commits', r'currently (\d[\d,]*) commits', expected_total),
    ('plan total rows', r'(\d[\d,]*) rows at this revision', expected_total),
    ('plan history rows', r'history, (\d[\d,]*) rows', expected_total),
    ('incremental rows', r'the (\d[\d,]*) rows previously in this ledger', expected_inc),
    ('appended rows', r'only the (\d[\d,]*) rows appended', expected_inc),
):
    found = re.findall(pat, prose)
    if not found:
        print(f'ledger size mention missing: {label}'); bad = True
        continue
    for tok in found:
        if int(tok.replace(',', '')) != expected:
            print(f'ledger size mention mismatch: {label} {tok} (expected {expected:,})'); bad = True
found = re.findall(r'pre-start rows \((\d[\d,]*) of (\d[\d,]+),', prose)
if not found:
    print('ledger size mention missing: pre-start rows'); bad = True
else:
    for a, b in found:
        if int(a.replace(',', '')) != expected_pre or int(b.replace(',', '')) != expected_total:
            print(f'ledger size mention mismatch: pre-start rows {a} of {b} (expected {expected_pre:,} of {expected_total:,})'); bad = True

# (3) triage totals line must match the rows
triage_rows = []
triage_meta = {}
triage_dates = []
for line in triage_text.split('\n'):
    mm = re.match(r'^- ([0-9]{2}-[0-9]{2}) `([0-9a-f]+)` ([A-Z]+:[A-Z]+) — (.+)$', line)
    if mm:
        triage_rows.append((mm.group(2), mm.group(3)))
        triage_meta[mm.group(2)] = (mm.group(3), mm.group(4))
        triage_dates.append((mm.group(2), mm.group(1)))
tcounts = {}
for _, code in triage_rows:
    tcounts[code] = tcounts.get(code, 0) + 1
mt = re.search(r'^Classification totals \([^)]*\): (.*?) \(total (\d+)\)\.$', triage_text, re.M)
if not mt:
    print('triage totals line missing'); bad = True
else:
    recorded = {k: int(v) for k, v in re.findall(r'`([^`]+)` (\d+)', mt.group(1))}
    if any(recorded.get(k, 0) != tcounts.get(k, 0) for k in set(recorded) | set(tcounts)):
        print(f'triage totals mismatch: recorded {recorded}, computed {tcounts}'); bad = True
    if int(mt.group(2)) != len(triage_rows):
        print(f'triage total count mismatch: recorded {mt.group(2)}, rows {len(triage_rows)}'); bad = True

# (3e) ledger and triage dates must be valid and match git author dates
def git_author_dates(repo, rev, extra=()):
    out = run(['git', '-C', repo, 'log', *extra, '--format=%H %ad', '--date=short', rev])
    dates = {}
    for line in out.splitlines():
        parts = line.split()
        if len(parts) == 2:
            dates[parts[0]] = parts[1]
    return dates
dev_author_dates = git_author_dates(dev_repo, dev_branch, ("--no-merges",))
for h, d in ledger_dates:
    try:
        datetime.date.fromisoformat(d)
    except ValueError:
        print(f'ledger row has invalid date {d}: {h}'); bad = True
        continue
    actual = dev_author_dates.get(h)
    if actual is None:
        print(f'ledger row date check commit not found in {dev_branch}: {h}'); bad = True
    elif actual != d:
        print(f'ledger row date mismatch for {h}: recorded {d}, git author date {actual}'); bad = True
triage_author_dates = git_author_dates(audit_repo, audit_branch)
for h, md in triage_dates:
    try:
        datetime.date.fromisoformat(f'2000-{md}')
    except ValueError:
        print(f'triage row has invalid date {md}: {h}'); bad = True
        continue
    matches = [full for full in triage_author_dates if full.startswith(h)]
    if len(matches) != 1:
        print(f'triage row date check needs a unique commit for {h}, matched {len(matches)}'); bad = True
        continue
    actual_md = triage_author_dates[matches[0]][5:]
    if actual_md != md:
        print(f'triage row date mismatch for {h}: recorded {md}, git author date {actual_md}'); bad = True

# (3d) C-table and triage Unit/Uxx-yyy task references must exist in tasks.md
valid_task_ids = set(re.findall(r'^\|\s*(U\d{2}-\d{3})\s*\|', open('docs/port-geth/tasks.md', encoding='utf-8').read(), re.M))
for line in triage_text.split('\n'):
    if re.match(r'^\| C-\d{3} \|', line):
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        placement = cells[3] if len(cells) > 3 else ''
        ids = re.findall(r'U\d{2}-\d{3}', placement)
        for tid in ids:
            if tid not in valid_task_ids:
                print(f'triage C-table row refers to unknown task {tid}'); bad = True
        if 'Not implemented' not in placement and not ids:
            print(f'triage C-table row has no task placement: {line[:120]}'); bad = True
    elif re.match(r'^- [0-9]{2}-[0-9]{2} `', line):
        refs = set(re.findall(r'\bU\d{2}-\d{3}\b', line))
        for m in re.finditer(r'\bUnits?\b([^.;\n]*)', line):
            for tok in re.findall(r'\b\d{2}-\d{3}\b', m.group(1)):
                refs.add('U' + tok)
        for tid in refs:
            if tid not in valid_task_ids:
                print(f'triage row refers to unknown task {tid}: {line[:120]}'); bad = True

# (3c) triage same-as/same-patch-id/same-policy rows must carry the referenced row's classification code
same_as_re = r'same (?:patch(?:-id `?[0-9a-f]{7,64}`?)? |policy )?as `?([0-9a-f]{7,40})`?'

def resolve_triage_hash(t):
    hits = [k for k in triage_meta if k.startswith(t)]
    if not hits and len(t) > 9:
        probe = subprocess.run(['git', '-C', audit_repo, 'rev-parse', '--verify', '--quiet', f'{t}^{{commit}}'], capture_output=True, text=True)
        full = probe.stdout.strip() if probe.returncode == 0 else ''
        if full:
            hits = [k for k in triage_meta if full.startswith(k)]
    return hits

def check_same_as(row_desc, code, text):
    global bad
    for t in re.findall(same_as_re, text):
        hits = resolve_triage_hash(t)
        if not hits:
            print(f'{row_desc} refers to unknown same-as row {t}'); bad = True
        elif len(hits) > 1:
            print(f'{row_desc} refers to ambiguous same-as prefix {t} ({", ".join(sorted(hits))})'); bad = True
        elif triage_meta[hits[0]][0] != code:
            print(f'{row_desc} classification {code} differs from same-as row {hits[0]} ({triage_meta[hits[0]][0]})'); bad = True

for h, (code, rat) in triage_meta.items():
    check_same_as(f'triage row {h}', code, rat)

for line in triage_text.split('\n'):
    if not re.match(r'^\| C-\d{3} \|', line):
        continue
    cells = [c.strip() for c in line.strip().strip('|').split('|')]
    if len(cells) < 2 or not re.search(same_as_re, cells[1]):
        continue
    hashes = re.findall(r'`([0-9a-f]{7,40})`', cells[1])
    row_hits = resolve_triage_hash(hashes[0]) if hashes else []
    if len(row_hits) != 1:
        print(f'triage C-table row {cells[0]} primary hash does not resolve to a unique triage row'); bad = True
        continue
    check_same_as(f'triage C-table row {cells[0]}', triage_meta[row_hits[0]][0], cells[1])

# (3b) recorded triage coverage head must equal the live audit head
mh = re.search(r'^- Triage coverage head at this revision: `([0-9a-f]{40})`', triage_text, re.M)
if not mh:
    print('triage coverage head missing'); bad = True
else:
    live_audit_head = run(['git', '-C', audit_repo, 'rev-parse', '--verify', f'{audit_branch}^{{commit}}']).strip()
    if mh.group(1) != live_audit_head:
        print(f'triage coverage head mismatch: recorded {mh.group(1)} vs live {audit_branch} {live_audit_head}'); bad = True

# (4) triage hash set must equal git rev-list <geth baseline>..<audit branch> in the audit repo
expected = set(run(['git', '-C', audit_repo, 'rev-list', f'{geth_baseline}..{audit_branch}']).split())
resolved = set()
for h, _ in triage_rows:
    probe = subprocess.run(['git', '-C', audit_repo, 'rev-parse', '--verify', '--quiet', f'{h}^{{commit}}'], capture_output=True, text=True)
    full = probe.stdout.strip() if probe.returncode == 0 else ''
    if not full:
        print(f'triage hash does not resolve in audit repo: {h}'); bad = True
        continue
    if full not in expected:
        print(f'triage hash outside {geth_baseline[:9]}..{audit_branch}: {h}'); bad = True
    resolved.add(full)
if resolved != expected:
    print(f'triage coverage mismatch: missing {len(expected - resolved)}, extra {len(resolved - expected)}'); bad = True

# (5) hashes in triage section 3 candidate table must resolve (documented external work commit excluded)
whitelist = {'cad5b9fc244847f4f0c16913f5f0487524c4bf14'}
for line in triage_text.split('\n'):
    if re.match(r'^\| C-\d{3} \|', line):
        for h in re.findall(r'`([0-9a-f]{7,40})`', line):
            if h in whitelist or any(w.startswith(h) for w in whitelist):
                continue
            r = subprocess.run(['git', '-C', audit_repo, 'cat-file', '-e', f'{h}^{{commit}}'], capture_output=True)
            if r.returncode != 0:
                print(f'triage section 3 hash unresolved: {h}'); bad = True

# (5b) every A:XDC triage row hash must be cited in plan.md or a unit doc
plan_text = open('docs/port-geth/plan.md', encoding='utf-8').read()
unit_text = ''.join(open(p, encoding='utf-8').read() for p in glob.glob('docs/port-geth/u[0-9][0-9]-*.md'))
for h, code in triage_rows:
    if code == 'A:XDC' and not re.search(r'(?<![0-9a-f])' + re.escape(h) + r'(?![0-9a-f])', plan_text + unit_text):
        print(f'triage A:XDC hash not cited in plan/u docs: {h}'); bad = True
# (6) every A row hash must appear in its own task section or in that task's appendix group of the unit doc
def task_sections(txt):
    secs = {}; cur = None; buf = []
    for line in txt.split('\n'):
        mm = re.match(r'^## Task (U\d{2}-\d{3})\s*$', line)
        if mm:
            if cur: secs[cur] = '\n'.join(buf)
            cur = mm.group(1); buf = []
        elif line.startswith('## '):
            if cur: secs[cur] = '\n'.join(buf)
            cur = None; buf = []
        else:
            if cur is not None:
                buf.append(line)
    if cur: secs[cur] = '\n'.join(buf)
    return secs
unit_cache = {}
for path in glob.glob('docs/port-geth/u[0-9][0-9]-*.md'):
    txt = open(path, encoding='utf-8').read()
    unit_cache[path] = (txt, task_sections(txt))
for h, code in ledger_rows:
    if not code.startswith('A:U'):
        continue
    tid = code[2:]
    unit = tid[1:3]
    paths = [p for p in unit_cache if os.path.basename(p).startswith('u%s-' % unit)]
    if len(paths) != 1:
        print(f'{h}: unit doc for {tid} not found'); bad = True; continue
    txt, secs = unit_cache[paths[0]]
    body = secs.get(tid, '')
    ap = re.search(r'^- `%s`: (.*)$' % re.escape(tid), txt, re.M)
    pat = r'(?<![0-9a-f])(?:' + re.escape(h) + r'|' + re.escape(h[:10]) + r')(?![0-9a-f])'
    if re.search(pat, body) or (ap and re.search(pat, ap.group(1))):
        continue
    print(f'{h}: not in {tid} section or appendix group of {paths[0]}'); bad = True

# (7) plan section 6.3.2 explicit anchors must be recorded with a code in triage or ledger
ams = list(re.finditer(r'Explicit anchors:.*', plan_text))
if not ams:
    print('plan Explicit anchors line missing'); bad = True
else:
    triage_codes = [h for h, _ in triage_rows]
    ledger_codes = [h for h, _ in ledger_rows]
    for am in ams:
        for tok in re.findall(r'`([^`]+)`', am.group(0)):
            if re.fullmatch(r'[0-9a-f]{7,40}', tok):
                found = any(h.startswith(tok) for h in triage_codes) or any(h.startswith(tok) for h in ledger_codes)
                if not found:
                    print(f'plan anchor not recorded in triage or ledger: {tok}'); bad = True
            elif (re.fullmatch(r'F-\d{4}-\d{5}', tok) or re.fullmatch(r'[A-Z][A-Z0-9_]+', tok)) and tok not in triage_text:
                print(f'plan anchor identifier not recorded in triage.md: {tok}'); bad = True
# (8) rationale honesty: rows claiming no Go change must not change non-test .go files,
# and M:META/M:UPSTREAM rows changing non-test .go files must carry an explicit marker
rat_rows = []
for line in ledger_text.split('\n'):
    mm = re.match(r'^- [0-9]{4}-[0-9]{2}-[0-9]{2} `([0-9a-f]{40})` \S+ — (.+)$', line)
    if mm:
        rat_rows.append((mm.group(1), mm.group(2)))
def claims_no_go(r):
    low = r.lower()
    return any(p in low for p in ('no go non-test change', 'no go/behaviour', 'no go/behavior', 'no go behaviour', 'no go behavior'))
changed = {}
cur = None
for line in run(['git', '-C', dev_repo, 'log', '--no-merges', '--name-only', '--format=@@%H', dev_branch]).split('\n'):
    if line.startswith('@@'):
        cur = line[2:].strip(); changed[cur] = []
    elif line.strip() and cur:
        changed[cur].append(line.strip())
code_by_hash = dict(ledger_rows)
meta_markers = ('metadata change', 'metadata only', 'test/metadata only', 'metadata/test-only', 'version bump', 'rubric-classified m:meta')
upstream_markers = ('cites upstream geth pr', 'pre-start heuristic', 'patch identical to a geth', 'upstream', 'geth', 'baseline', 'parity')
for h, r in rat_rows:
    hit = [f for f in changed.get(h, []) if f.endswith('.go') and not f.endswith('_test.go')]
    if not hit:
        continue
    if claims_no_go(r):
        print(f'{h}: rationale claims no Go change but changes {", ".join(hit[:4])}'); bad = True
    code = code_by_hash.get(h, '')
    if code == 'M:META' and not any(m in r.lower() for m in meta_markers):
        print(f'{h}: M:META row changes {", ".join(hit[:4])} without a metadata marker'); bad = True
    if code == 'M:UPSTREAM' and not any(m in r.lower() for m in upstream_markers):
        print(f'{h}: M:UPSTREAM row changes {", ".join(hit[:4])} without an upstream marker'); bad = True
# (9) M:UPSTREAM anchors must resolve: cited geth PRs in baseline messages, subject-match hashes in baseline ancestry
geth_msgs = run(['git', '-C', geth_repo, 'log', geth_baseline, '--format=%s%n%b'])
geth_prs = {int(x) for x in re.findall(r'#(\d+)', geth_msgs)}
for h, r in rat_rows:
    for grp in re.findall(r'\(cites upstream geth PRs? ((?:#\d+(?:, )?)+) present in v1\.17\.11\)', r):
        for tok in re.findall(r'#(\d+)', grp):
            if int(tok) not in geth_prs:
                print(f'{h}: cites upstream geth PR #{tok} not present in the geth v1.17.11 baseline messages'); bad = True
    for sha in re.findall(r'pre-start heuristic: subject matches geth v1\.17\.11 commit ([0-9a-f]{10})', r):
        if subprocess.run(['git', '-C', geth_repo, 'merge-base', '--is-ancestor', sha, geth_baseline], capture_output=True).returncode != 0:
            print(f'{h}: subject-match anchor {sha} is not in the geth v1.17.11 baseline ancestry'); bad = True
sys.exit(1 if bad else 0)
PY

# tasks.md dependency graph and unit-doc heading consistency
python3 - "$tasks" <<'PY' || fail "task dependency checks failed"
import re, sys
path = sys.argv[1]
tasks = {}
bad = False
for line in open(path, encoding='utf-8'):
    if not line.startswith('| U'):
        continue
    cells = line.strip().strip('|').split('|', 4)
    tid = cells[0].strip()
    if len(cells) < 4 or not re.fullmatch(r'U[0-9]{2}-[0-9]{3}', tid):
        print(f'malformed task row: {line.strip()}')
        bad = True
        continue
    if tid in tasks:
        print(f'duplicate task: {tid}')
        bad = True
        continue
    tasks[tid] = cells[3].strip()
for tid, deps in tasks.items():
    if not deps:
        continue
    for entry in (e.strip() for e in deps.split(';')):
        if not entry:
            print(f'{tid}: empty dependency entry')
            bad = True
            continue
        m = re.fullmatch(r'(U[0-9]{2}-[0-9]{3})', entry)
        if m:
            ids = [m.group(1)]
        else:
            r = re.fullmatch(r'(U[0-9]{2})-([0-9]{3})\s+-\s+(U[0-9]{2})-([0-9]{3})', entry)
            if not r or r.group(1) != r.group(3) or int(r.group(2)) > int(r.group(4)):
                print(f'{tid}: malformed dependency entry {entry!r}')
                bad = True
                continue
            unit, lo, hi = r.group(1), int(r.group(2)), int(r.group(4))
            start_id, end_id = f'{unit}-{lo:03d}', f'{unit}-{hi:03d}'
            for endpoint in (start_id, end_id):
                if endpoint not in tasks:
                    print(f'{tid}: missing dependency {endpoint}')
                    bad = True
            ids = [d for d in tasks if d.startswith(unit + '-') and lo <= int(d.split('-')[1]) <= hi]
        for dep in ids:
            if dep not in tasks:
                print(f'{tid}: missing dependency {dep}')
                bad = True
            elif dep >= tid:
                print(f'{tid}: non-smaller dependency {dep}')
                bad = True
sys.exit(1 if bad else 0)
PY

python3 - "$tasks" <<'PY' || fail "unit heading checks failed"
import glob, os, re, sys
tasks_path = sys.argv[1]
task_ids = []
for line in open(tasks_path, encoding='utf-8'):
    if not line.startswith('| U'):
        continue
    m = re.match(r'\|\s*(U[0-9]{2}-[0-9]{3})\s*\|', line)
    if m:
        task_ids.append(m.group(1))
bad = False
headings = {}
for path in sorted(glob.glob('docs/port-geth/u[0-9][0-9]-*.md')):
    text = open(path, encoding='utf-8').read()
    for tid in re.findall(r'^## Task (U[0-9]{2}-[0-9]{3})\s*$', text, re.M):
        if tid in headings:
            print(f'duplicate task heading {tid} in {path} and {headings[tid]}')
            bad = True
            continue
        headings[tid] = path
for tid in task_ids:
    if tid not in headings:
        print(f'missing task heading {tid} in unit doc')
        bad = True
for tid, path in headings.items():
    if tid not in task_ids:
        print(f'orphan task heading {tid} in {path}')
        bad = True
    elif not os.path.basename(path).startswith(f'u{tid[1:3]}-'):
        print(f'task heading {tid} in wrong unit doc {path} (expected u{tid[1:3]}-*.md)')
        bad = True
sys.exit(1 if bad else 0)
PY

# docs/adr README index: every ADR file listed, links resolve, recorded gaps marked not ported
python3 - <<'PY' || fail "ADR index checks failed"
import glob, os, re, sys
bad = False
d = 'docs/adr'
readme = os.path.join(d, 'README.md')
txt = open(readme, encoding='utf-8').read() if os.path.exists(readme) else ''
if not txt:
    print('missing docs/adr/README.md'); bad = True
clean_txt = re.sub(r'<!--.*?-->', '', txt, flags=re.S)
table_link_targets = re.findall(r'\]\(([^)]+)\)', '\n'.join(l for l in clean_txt.split('\n') if l.startswith('|')))
linked_basenames = {os.path.basename(t.split('#', 1)[0]) for t in table_link_targets if '://' not in t}
for f in sorted(glob.glob(os.path.join(d, '[0-9]*.md'))):
    base = os.path.basename(f)
    if base not in linked_basenames:
        print(f'ADR not listed in docs/adr/README.md: {base}'); bad = True
for target in re.findall(r'\]\(([^)]+)\)', clean_txt):
    if '://' in target or target.startswith('#'):
        continue
    p = os.path.normpath(os.path.join(d, target.split('#')[0]))
    if not os.path.exists(p):
        print(f'ADR README link target missing: {target}'); bad = True
if 'Not ported (recorded gaps)' not in txt:
    print('ADR README not-ported section missing'); bad = True
for num in ('0001', '0004', '0005'):
    if not re.search(r'^\|\s*%s\s*\|' % num, txt, re.M):
        print(f'ADR gap not recorded as not ported in docs/adr/README.md: {num}'); bad = True
sys.exit(1 if bad else 0)
PY

# GLOSSARY header note must cover every unresolved relative link target
python3 - <<'PY' || fail "GLOSSARY link note checks failed"
import os, re, sys
bad = False
txt = open('GLOSSARY.md', encoding='utf-8').read()
lines = txt.split('\n')
note = lines[4] if len(lines) > 4 else ''
tokens = [t for t in re.findall(r'`([^`]+)`', note) if '/' in t or t.endswith('.go')]
def covered(target):
    for t in tokens:
        if t == target:
            return True
        if t.endswith('/...') and target.startswith(t[:-4] + '/'):
            return True
    return False
seen = set()
for target in re.findall(r'\]\(([^)]+)\)', txt):
    if '://' in target or target.startswith('#') or target in seen:
        continue
    seen.add(target)
    path_part = target.split('#', 1)[0]
    if not path_part or os.path.exists(path_part):
        continue
    if not covered(path_part):
        print(f'GLOSSARY unresolved link target not covered by the header note: {target}'); bad = True
sys.exit(1 if bad else 0)
PY

# English deliverables must not contain CJK ideographs or CJK/fullwidth punctuation
python3 - <<'PY' || fail "English CJK checks failed"
import glob, re, sys
files = ['GLOSSARY.md', 'docs/adr/README.md'] + sorted(glob.glob('docs/adr/[0-9]*.md')) + sorted(glob.glob('docs/port-geth/*.md'))
pat = re.compile(r'[\u3000-\u303f\u3400-\u9fff\uff00-\uffef]')
bad = False
for path in files:
    for n, line in enumerate(open(path, encoding='utf-8'), 1):
        for m in pat.finditer(line):
            print(f'{path}:{n}: non-ASCII CJK/fullwidth punctuation {m.group()!r}')
            bad = True
sys.exit(1 if bad else 0)
PY

exit "$bad"
