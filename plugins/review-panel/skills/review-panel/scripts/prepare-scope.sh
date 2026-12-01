#!/usr/bin/env bash
# Extract the exact review scope once, so every finder head reads the same
# bytes and nobody re-derives the diff: scope.md (refs, tree, file list),
# diff.patch, files.txt, a facts.md skeleton seeded with every pin found in
# the added lines, and an empty heads/ directory for head outputs.
# Usage: prepare-scope.sh <base-ref> <head-ref> [--pr <n>] [--out <dir>]
#        prepare-scope.sh --pr <n> [--out <dir>]        (Azure Repos: base and head from the PR itself)
#        prepare-scope.sh --uncommitted [--out <dir>]   (working tree vs HEAD, untracked included)
#        prepare-scope.sh --plan <path> [--out <dir>]   (design review of one plan file, ignored files allowed)
#        prepare-scope.sh --cleanup <scope-dir>         (remove the reviewed tree of a scope, after the docket)
#        add --coverage <lcov|cobertura> (repeatable) [--complexity <lizard.csv>] to a branch
#        or PR scope: facts.md gets the CRAP of every changed function (scripts/crap.py).
#        The coverage must come from the reviewed head (a CI artifact for a PR); never run PR code.
# Also writes scope.env (MODE, BASE_SHA, HEAD_SHA, REPO, PATCH_SHA256): the
# runners derive their target from it and refuse a drifted checkout.
# A head that is not checked out (a PR, another branch) gets a detached worktree
# at HEAD_SHA under $TMPDIR, recorded as TREE in scope.env: the finders read it,
# so the checkout may sit on any branch and carry unrelated edits.
# `--pr <n>` without refs reads the PR with `az repos pr show`: head is
# lastMergeSourceCommit; base is lastMergeTargetCommit for a completed PR, else
# the merge base of origin/<target> and the head. PR_STATUS, PR_DRAFT and
# PR_TARGET go into scope.env and scope.md; a completed or abandoned PR warns
# that the review is post-merge.
# Every az call passes --org (and --project where az takes it) from the profile
# and is bounded to REVIEW_PANEL_AZ_TIMEOUT seconds (default 20). A best-effort
# call that times out or fails prints one WARN line with the cause and the
# stderr tail, and the scope continues.
# Default out dir: .claude/.review/<head-short> (keep it gitignored). Prints the dir.
# The review profile of the repo (scripts/profile.sh) names the PR host for the
# sibling pull requests and the paths that count as the review harness.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(git rev-parse --show-toplevel)"
cd "${repo}"
# shellcheck disable=SC1091
. "${here}/pins.sh"   # uncommitted_patch: same bytes here and in the runners' integrity check
# shellcheck disable=SC1091
. "${here}/profile.sh"
load_profile "${repo}" || exit 1
base="" head="" pr="" out="" uncommitted=0 plan="" cleanup="" complexity=""
coverage=()
while [ $# -gt 0 ]; do
  case "$1" in
    --pr) pr="$2"; shift 2 ;;
    --out) out="$2"; shift 2 ;;
    --uncommitted) uncommitted=1; shift ;;
    --plan) plan="$2"; shift 2 ;;
    --cleanup) cleanup="$2"; shift 2 ;;
    --coverage) coverage+=("--coverage" "$2"); shift 2 ;;
    --complexity) complexity="$2"; shift 2 ;;
    -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
    *) if [ -z "${base}" ]; then base="$1"; elif [ -z "${head}" ]; then head="$1"; else echo "unexpected argument: $1" >&2; exit 2; fi; shift ;;
  esac
done

if [ -n "${cleanup}" ]; then
  [ -f "${cleanup}/scope.env" ] || { echo "FAIL: ${cleanup}/scope.env not found; --cleanup takes a scope dir" >&2; exit 1; }
  TREE=""
  # shellcheck disable=SC1091
  . "${cleanup}/scope.env"
  if [ -n "${TREE}" ] && [ -d "${TREE}" ]; then
    # Only this scope's own worktree: never a global `git worktree prune`, whose
    # entries can belong to other sessions.
    git worktree remove --force "${TREE}" && echo "removed the reviewed tree ${TREE}" >&2
  else
    echo "no reviewed tree to remove for ${cleanup}" >&2
  fi
  exit 0
fi

AZ_TIMEOUT="${REVIEW_PANEL_AZ_TIMEOUT:-20}"
case "${AZ_TIMEOUT}" in *[!0-9]*|""|0) echo "FAIL: REVIEW_PANEL_AZ_TIMEOUT=${AZ_TIMEOUT} is not a positive whole number of seconds" >&2; exit 2 ;; esac
# No EXIT trap for its cleanup: under bash 3.2 an EXIT trap turns an unbound-variable exit into
# status 0, and a caller would take a failed scope for a good one. A failed run leaves this small
# folder in $TMPDIR.
az_tmp="$(mktemp -d "${TMPDIR:-/tmp}/review-panel-az.XXXXXX")"
# az_call <name> <az args...>: one az call with --org from the profile (and --project for
# `repos pr list`, the only call here that takes it; `repos pr show` accepts --org only), bounded
# to AZ_TIMEOUT seconds. Output in ${az_tmp}/<name>.out and .err. Returns the az exit code, 124
# on a timeout.
az_call() {
  local name="$1" ado=() rc=0
  shift
  [ -n "${ADO_ORG}" ] && ado+=(--org "${ADO_ORG}")
  [ "$1 $2 $3" = "repos pr list" ] && [ -n "${ADO_PROJECT}" ] && ado+=(--project "${ADO_PROJECT}")
  bounded "${AZ_TIMEOUT}" "${az_tmp}/${name}.out" "${az_tmp}/${name}.err" az "$@" ${ado[@]+"${ado[@]}"} || rc=$?
  return "${rc}"
}
# az_why <name> <rc>: the cause of a failed az_call, on one line.
az_why() {
  local tail
  tail="$(tail -3 "${az_tmp}/$1.err" 2>/dev/null | tr '\n' ' ' | cut -c1-300)"
  if [ "$2" = 124 ]; then printf 'timed out after %s s' "${AZ_TIMEOUT}"; else printf 'exit %s' "$2"; fi
  [ -n "${tail}" ] && printf ': %s' "${tail}"
  [ -n "${ADO_ORG}" ] || printf ' (no adoOrg in the review profile and none in the origin URL, so az used its own default org)'
  return 0
}

pr_status="" pr_draft="" pr_target=""
if [ -n "${pr}" ] && [ -z "${base}" ] && [ -z "${head}" ] && [ -z "${plan}" ] && [ "${uncommitted}" = 0 ]; then
  [ "${PR_HOST}" = azure-repos ] \
    || { echo "FAIL: --pr ${pr} without refs reads the pull request from Azure Repos only (pr host: ${PR_HOST}); pass <base-ref> <head-ref> as well" >&2; exit 2; }
  rc=0
  az_call pr repos pr show --id "${pr}" -o json || rc=$?
  [ "${rc}" = 0 ] || { echo "FAIL: could not read pull request ${pr}: az repos pr show $(az_why pr "${rc}")" >&2; exit 1; }
  pr_fields="$(python3 - "${az_tmp}/pr.out" <<'PRJSON'
import json, shlex, sys
d = json.load(open(sys.argv[1]))
def sha(k):
    return (d.get(k) or {}).get("commitId") or ""
f = {"pr_status": d.get("status") or "", "pr_draft": str(bool(d.get("isDraft"))).lower(),
     "pr_target": (d.get("targetRefName") or "").replace("refs/heads/", "", 1),
     "pr_source_ref": d.get("sourceRefName") or "", "pr_target_ref": d.get("targetRefName") or "",
     "pr_head": sha("lastMergeSourceCommit"), "pr_target_sha": sha("lastMergeTargetCommit")}
for k, v in f.items():
    print(f"{k}={shlex.quote(v)}")
PRJSON
)" || { echo "FAIL: az repos pr show ${pr} returned no readable pull request" >&2; exit 1; }
  pr_source_ref="" pr_target_ref="" pr_head="" pr_target_sha=""
  eval "${pr_fields}"
  [ -n "${pr_head}" ] || { echo "FAIL: pull request ${pr} has no lastMergeSourceCommit" >&2; exit 1; }
  # A completed PR's source branch may be gone: fetch by commit first, then by ref. Best effort.
  for c in "${pr_head}" "${pr_target_sha}"; do
    [ -z "${c}" ] || git cat-file -e "${c}^{commit}" 2>/dev/null \
      || GIT_TERMINAL_PROMPT=0 bounded 120 /dev/null "${az_tmp}/fetch.err" git fetch --quiet origin "${c}" \
      || GIT_TERMINAL_PROMPT=0 bounded 120 /dev/null "${az_tmp}/fetch.err" git fetch --quiet origin "${pr_source_ref}" "${pr_target_ref}" \
      || true
  done
  git cat-file -e "${pr_head}^{commit}" 2>/dev/null \
    || { echo "FAIL: the head ${pr_head:0:12} of pull request ${pr} is not in this clone and could not be fetched; run git fetch origin ${pr_source_ref}" >&2; exit 1; }
  head="${pr_head}"
  if [ "${pr_status}" = completed ] || ! git rev-parse --verify --quiet "origin/${pr_target}^{commit}" >/dev/null; then
    # After the merge, origin/<target> contains the head, so a merge base there is the head itself.
    [ -n "${pr_target_sha}" ] && git cat-file -e "${pr_target_sha}^{commit}" 2>/dev/null \
      || { echo "FAIL: the target commit ${pr_target_sha:0:12} of pull request ${pr} is not in this clone; run git fetch origin" >&2; exit 1; }
    base="${pr_target_sha}"
  else
    base="$(git merge-base "origin/${pr_target}" "${head}")"
  fi
  echo "pull request ${pr}: status ${pr_status}, draft ${pr_draft}, target ${pr_target}, head ${head:0:12}, base ${base:0:12}" >&2
  case "${pr_status}" in
    completed|abandoned) echo "WARN: post-merge review; findings become follow-ups, not fixes (pull request ${pr} is ${pr_status})" >&2 ;;
  esac
fi

mode="branch"
if [ -n "${plan}" ]; then
  [ -f "${plan}" ] || { echo "FAIL: plan file ${plan} not found" >&2; exit 1; }
  mode="plan"; head_sha="$(git rev-parse HEAD)"; base_sha="${head_sha}"; merge_base="${head_sha}"
  label="plan-$(basename "${plan%.md}")"
elif [ "${uncommitted}" = 1 ]; then
  mode="uncommitted"; head_sha="$(git rev-parse HEAD)"; base_sha="${head_sha}"; merge_base="${head_sha}"
  label="uncommitted-$(git rev-parse --short HEAD)"
else
  [ -n "${base}" ] && [ -n "${head}" ] || { echo "usage: prepare-scope.sh <base-ref> <head-ref> [--pr n] [--out dir] | --uncommitted" >&2; exit 2; }
  base_sha="$(git rev-parse --verify "${base}^{commit}")"
  head_sha="$(git rev-parse --verify "${head}^{commit}")"
  merge_base="$(git merge-base "${base_sha}" "${head_sha}")"
  label="$(git rev-parse --short "${head_sha}")"
fi
if [ -z "${out}" ]; then
  out=".claude/.review/${label}"
  git check-ignore -q "${out}/scope.md" \
    || echo "WARN: .claude/.review/ is not gitignored in this repo; add the line .claude/.review/ to .gitignore so a scope is never committed" >&2
fi
mkdir -p "${out}/heads"
out_abs="$(cd "${out}" && pwd)"

if [ "${mode}" = plan ]; then
  git diff --no-index -- /dev/null "${plan}" > "${out}/diff.patch" || true
  printf '%s\n' "${plan}" > "${out}/files.txt"
  stat="plan file $(wc -l < "${plan}" | tr -d ' ') lines"
elif [ "${uncommitted}" = 1 ]; then
  uncommitted_patch "${repo}" "${out_abs}" > "${out}/diff.patch"
  { git diff --name-only HEAD "${UNC_SPEC[@]}"; git ls-files --others --exclude-standard "${UNC_SPEC[@]}"; } | sort -u > "${out}/files.txt"
  stat="$(git diff --stat HEAD "${UNC_SPEC[@]}" | tail -1)"
else
  git diff "${merge_base}" "${head_sha}" > "${out}/diff.patch"
  git diff --name-only "${merge_base}" "${head_sha}" | sort > "${out}/files.txt"
  stat="$(git diff --stat "${merge_base}" "${head_sha}" | tail -1)"
fi
[ -s "${out}/diff.patch" ] || { echo "FAIL: empty diff for the requested scope (uncommitted work needs 'git add -N' for new files, or pass --uncommitted; a plan file needs --plan)" >&2; exit 1; }
patch_sha="$(shasum -a 256 "${out}/diff.patch" | cut -d' ' -f1)"
# A re-prepared scope first drops the reviewed tree of its previous run.
if [ -f "${out}/scope.env" ]; then
  # shellcheck disable=SC1091
  old_tree="$(TREE=""; . "${out}/scope.env" 2>/dev/null; echo "${TREE}")"
  if [ -n "${old_tree}" ] && [ -d "${old_tree}" ]; then git worktree remove --force "${old_tree}" 2>/dev/null || true; fi
fi
tree_dir=""
if [ "${mode}" = branch ] && [ "${head_sha}" != "$(git rev-parse HEAD)" ]; then
  tmp_root="${TMPDIR:-/tmp}"
  tree_dir="$(mktemp -d "${tmp_root%/}/review-panel-tree.XXXXXX")"
  tree_dir="$(cd "${tree_dir}" && pwd -P)"
  git worktree add --quiet --detach "${tree_dir}" "${head_sha}" >&2 \
    || { rm -rf "${tree_dir}"; echo "FAIL: could not add a worktree at ${head_sha:0:12} in ${tree_dir}; see the git error above. 'Operation not permitted' means a sandbox refused the write to $(git rev-parse --git-common-dir 2>/dev/null)/worktrees: see 'Sandboxed sessions' in the review-panel README" >&2; exit 1; }
  echo "reviewed tree: ${tree_dir} (detached at ${head_sha:0:12}; the checkout stays at $(git rev-parse --short HEAD)); remove it after the docket: prepare-scope.sh --cleanup ${out_abs}" >&2
fi
{
  # scope.env is sourced as shell: quote values that can carry spaces (this repo path does).
  echo "MODE=${mode}"; echo "REPO=\"${repo}\""; echo "BASE_SHA=${base_sha}"; echo "HEAD_SHA=${head_sha}"
  echo "MERGE_BASE=${merge_base}"; echo "PATCH_SHA256=${patch_sha}"; [ -n "${plan}" ] && echo "PLAN=\"${plan}\""; [ -n "${pr}" ] && echo "PR=${pr}"
  [ -n "${pr_status}" ] && { echo "PR_STATUS=${pr_status}"; echo "PR_DRAFT=${pr_draft}"; echo "PR_TARGET=\"${pr_target}\""; }
  [ -n "${tree_dir}" ] && echo "TREE=\"${tree_dir}\""
  true
} > "${out}/scope.env"

tree="$(git rev-parse "${head_sha}^{tree}")"
{
  echo "# Review scope"
  echo
  echo "- repo: ${repo}"
  echo "- mode: ${mode}"
  echo "- base: ${base:-HEAD} (${base_sha})"
  echo "- head: ${head:-working tree} (${head_sha}); tree ${tree}"
  echo "- merge-base: ${merge_base}"
  [ -n "${pr}" ] && echo "- pull request: #${pr}${pr_status:+, status ${pr_status}, draft ${pr_draft}, target ${pr_target}}"
  case "${pr_status}" in completed|abandoned) echo "- post-merge review: findings become follow-ups, not fixes" ;; esac
  [ -n "${tree_dir}" ] && echo "- reviewed tree: ${tree_dir} (a detached worktree at the head; the checkout is on another commit)"
  [ -n "${plan}" ] && echo "- plan file: ${plan}"
  echo "- prepared: $(date -u +%Y-%m-%dT%H:%MZ)"
  echo "- stat: ${stat}"
  echo
  echo "## Files ($(wc -l < "${out}/files.txt" | tr -d ' '))"
  echo
  sed 's/^/- /' "${out}/files.txt"
  echo
  # Rendered copies: a generated file that re-embeds a source file already in
  # scope costs every head a second full read of the same bytes and yields
  # duplicate findings against the copy. Measured 2026-08-19: 760 of 3933 diff
  # lines were reconcile.py re-embedded in a ConfigMap.
  dupes="$(python3 - "${out}/diff.patch" <<'PY'
import collections, re, sys
added = collections.defaultdict(set)
path = None
for line in open(sys.argv[1], errors="replace"):
    m = re.match(r"^\+\+\+ b/(.*)$", line.rstrip("\n"))
    if m:
        path = m.group(1); continue
    if path and line.startswith("+") and not line.startswith("+++"):
        s = line[1:].strip()
        if len(s) > 12:
            added[path].add(s)
seen = set()
names = sorted(added)
for i, a in enumerate(names):
    for b in names[i + 1:]:
        la, lb = added[a], added[b]
        if len(la) < 50 or len(lb) < 50:
            continue
        if max(len(la & lb) / len(la), len(la & lb) / len(lb)) < 0.8:
            continue
        # The rendered artifact is the generated copy; naming the wrong one
        # would tell every head to skip the source file. Fall back to the
        # superset, which is the one embedding the other.
        if "/rendered/" in a and "/rendered/" not in b:
            copy, src = a, b
        elif "/rendered/" in b and "/rendered/" not in a:
            copy, src = b, a
        else:
            copy, src = (a, b) if len(la) >= len(lb) else (b, a)
        if (copy, src) in seen:
            continue
        seen.add((copy, src))
        print(f"- `{copy}` is a generated copy of `{src}`: review the source, not the copy")
PY
)"
  if [ -n "${dupes}" ]; then
    echo "## Duplicated content (do not report findings against the copy)"
    echo
    printf '%s\n' "${dupes}"
    echo
  fi
  # Open sibling pull requests: a finding that a dependency is "missing from
  # base branch" is a false positive when a sibling PR supplies it. Best effort;
  # the PR host CLI may be absent or unauthenticated, and a scope must still be
  # preparable.
  case "${PR_HOST}" in
    azure-repos)
      siblings="" rc=0
      az_call siblings repos pr list --status active --query '[].[pullRequestId, sourceRefName, title]' -o tsv || rc=$?
      if [ "${rc}" = 0 ]; then
        siblings="$(awk -F'\t' 'NF{sub(/^refs\/heads\//, "", $2); printf "- !%s `%s`: %s\n", $1, $2, $3}' "${az_tmp}/siblings.out")"
      else
        echo "WARN: the sibling pull request lookup failed, az repos pr list $(az_why siblings "${rc}"); the scope continues without it" >&2
      fi
      reader="az repos" ;;
    github)
      # shellcheck disable=SC2016 # the jq program is single-quoted on purpose
      siblings="$(gh pr list --state open --limit 50 --json number,headRefName,title \
          --jq '.[] | "- #\(.number) `\(.headRefName)`: \(.title)"' 2>/dev/null || true)"
      reader="gh" ;;
    *) siblings="" reader="" ;;
  esac
  if [ -n "${siblings}" ]; then
    echo "## Open sibling pull requests (context, not scope)"
    echo
    printf '%s\n' "${siblings}"
    echo
    echo "A dependency absent from ${BASE_REF} may be supplied by one of these. Check before reporting it missing."
    echo
  else
    echo "## Open sibling pull requests"
    echo
    if [ -n "${reader}" ]; then
      echo "Not available (no ${reader} access, not authenticated, or none open). A cross-branch dependency cannot be ruled out from this scope alone."
    else
      echo "Not looked up (the PR host is not GitHub or Azure Repos, or the review profile sets prHost none). A cross-branch dependency cannot be ruled out from this scope alone."
    fi
    echo
  fi
  echo "Finders read diff.patch for content and facts.md for every pinned-dependency fact. Report findings only against the file list above."
  echo
  echo "Reading is wider than reporting. Read precedent at the reviewed tree with \`git show <head>:<path>\` and \`git grep <pattern> <head>\`, where <head> is the head SHA above. Never read precedent from the worktree: it can carry uncommitted edits in files outside this list, and this review is bound to the recorded tree. Read an established sibling in full when the claim is that this change omits an invariant the sibling enforces. The precedent that proves an omission usually sits in a file this change does not touch. Read \`scope.md\`, \`facts.md\`, \`diff.patch\` and \`files.txt\` from the scope directory named above, and nothing else in it. Never open another scope directory under \`.claude/.review/\`: those hold orchestrator working files."
} > "${out}/scope.md"

# Pins in the ADDED lines: digests, versions, tags, chart/image refs. Verify live, date it, fill the facts section.
{
  echo "# Fact sheet (orchestrator fills before the heads run; heads cite it, never re-fetch)"
  echo
  echo "## Pins found in added lines (verify against the live source, write the verdict and date below)"
  echo
  grep -E '^\+' "${out}/diff.patch" | grep -v '^+++' \
    | grep -oE '([A-Za-z0-9._/:-]+@sha256:[0-9a-f]{64}|sha256:[0-9a-f]{64}|[A-Za-z0-9._/-]+@[0-9a-f]{40}|[A-Za-z0-9_]*(SHA256|DIGEST|CHECKSUM)[A-Za-z0-9_]*[:= ]+"?[0-9a-f]{64}"?|[A-Za-z0-9._-]+==[0-9][A-Za-z0-9.+-]*|[A-Za-z0-9._/-]+/[A-Za-z0-9._-]+:v?[0-9]+\.[0-9]+[A-Za-z0-9._-]*|(version|tag|chart|targetRevision|appVersion|VERSION)[":= ]+"?v?[0-9]+\.[0-9]+[A-Za-z0-9.+-]*"?)' \
    | sort -u | sed 's/^/- [ ] /' || true
  echo
  echo "## Verified facts (what, where checked, as of YYYY-MM-DD)"
  echo
  echo "- "
  echo
  echo "## Fact-sheet gaps (finders append a line when a load-bearing claim has no fact here; the arbiter resolves)"
  echo
} > "${out}/facts.md"

# Change risk: the CRAP of each changed function, from a coverage report of the reviewed head.
if [ "${#coverage[@]}" -gt 0 ]; then
  if [ "${mode}" != branch ]; then
    echo "WARN: --coverage applies to a branch or PR scope; this ${mode} scope gets no CRAP section" >&2
  else
    crap_args=(--base "${merge_base}" --head "${head_sha}" "${coverage[@]}" --format markdown)
    [ -z "${complexity}" ] || crap_args+=(--complexity "${complexity}")
    if crap_md="$(python3 "${here}/crap.py" "${crap_args[@]}" 2>&1)"; then
      {
        echo "## Change risk (CRAP, computed by scripts/crap.py; a pointer to read closely, not a finding)"
        echo
        printf '%s\n' "${crap_md}"
        echo
      } >> "${out}/facts.md"
    else
      echo "WARN: crap.py failed, the scope continues without a CRAP section: ${crap_md}" >&2
    fi
  fi
fi

hits="$(harness_hits "${out}/files.txt")"
if [ -n "${hits}" ]; then
  echo "WARN: the candidate changes the review harness itself ($(wc -l <<< "${hits}" | tr -d ' ') files: $(tr '\n' ' ' <<< "${hits}")): read those hunks first; the profile and the repo rules the finders read come from this checkout" >&2
  echo "HARNESS_CHANGED=1" >> "${out}/scope.env"
fi
rm -rf "${az_tmp}"
echo "${out_abs}"
echo "scope: $(wc -l < "${out}/files.txt" | tr -d ' ') files, $(wc -l < "${out}/diff.patch" | tr -d ' ') diff lines, tree ${tree:0:12}; fill facts.md before run-heads.sh" >&2
