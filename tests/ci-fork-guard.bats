#!/usr/bin/env bats
# Offline, text-only checks for the repository's block-mapping workflows.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    WF="$ROOT/.github/workflows"
    FIXTURES="$ROOT/tests/fixtures/ci-fork-guard"
    GUARD="github.event_name != 'pull_request' || github.event.pull_request.head.repo.full_name == github.repository"
}

# check_fork_guard <workflow>: only a job-level if can protect a runner.
# Read event names from the on block, and runner labels from runs-on (including
# block lists). Compare the guard literally after trimming its optional wrapper.
check_fork_guard() {
    awk -v guard="$GUARD" '
        function trim(s) {
            sub(/^[ \t]+/, "", s)
            sub(/[ \t]+$/, "", s)
            return s
        }
        function fail(message) {
            print FILENAME ": " message
            failures++
        }
        function flush_job() {
            if (pr && hosted && !guarded)
                fail("job " job " needs the exact job-level fork guard")
            hosted = guarded = 0
            section = ""
        }
        /^[ \t]*($|#)/ { next }
        {
            text = $0
            indent = match(text, /[^ ]/) - 1
            if (indent == 0) {
                if (in_jobs) flush_job()
                in_on = text ~ /^on:/
                in_jobs = text ~ /^jobs:[ \t]*$/
                job_indent = 0
            }
            if (in_on) {
                events = text
                gsub(/[\047"\[\]{},:]/, " ", events)
                n = split(events, words, /[ \t]+/)
                for (i = 1; i <= n; i++) {
                    if (words[i] == "pull_request") pr = 1
                    if (words[i] == "pull_request_target") target = 1
                }
            }
            if (!in_jobs || indent == 0) next
            if (!job_indent) job_indent = indent
            if (indent == job_indent && text ~ /:[ \t]*$/) {
                flush_job()
                job = trim(text)
                sub(/:.*$/, "", job)
                next
            }
            if (indent == job_indent + 2) {
                section = trim(text)
                sub(/:.*$/, "", section)
                value = text
                sub(/^[^:]*:[ \t]*/, "", value)
                if (section == "if") {
                    value = trim(value)
                    if (value ~ /^\$\{\{.*\}\}$/) {
                        sub(/^\$\{\{/, "", value)
                        sub(/\}\}$/, "", value)
                        value = trim(value)
                    }
                    guarded = (value == guard)
                }
            }
            if (section == "runs-on" && text ~ /self-hosted/) hosted = 1
        }
        END {
            if (in_jobs) flush_job()
            if (target) fail("pull_request_target is forbidden")
            exit(failures ? 1 : 0)
        }
    ' "$1"
}

@test "the checker accepts a guarded self-hosted pull_request job" {
    run check_fork_guard "$FIXTURES/guarded.yml"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "the checker rejects an unguarded self-hosted pull_request job" {
    run check_fork_guard "$FIXTURES/unguarded.yml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"job build needs"* ]]
}

@test "the checker rejects a wrong guard" {
    run check_fork_guard "$FIXTURES/wrong-guard.yml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"job build needs"* ]]
}

@test "the checker rejects pull_request_target even on a hosted runner" {
    run check_fork_guard "$FIXTURES/pull-request-target.yml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"pull_request_target is forbidden"* ]]
}

@test "the checker accepts the guard without an expression wrapper" {
    sed 's/${{ //; s/ }}//' "$FIXTURES/guarded.yml" > "$BATS_TEST_TMPDIR/plain.yml"
    run check_fork_guard "$BATS_TEST_TMPDIR/plain.yml"
    [ "$status" -eq 0 ]
}

@test "a step-level guard does not protect an unguarded job" {
    sed '/    if:/d; /      - run:/a\        if: ${{ github.event_name != '\''pull_request'\'' || github.event.pull_request.head.repo.full_name == github.repository }}' \
        "$FIXTURES/guarded.yml" > "$BATS_TEST_TMPDIR/step.yml"
    run check_fork_guard "$BATS_TEST_TMPDIR/step.yml"
    [ "$status" -ne 0 ]
}

@test "every job needs its own guard, including block-list runners" {
    cat "$FIXTURES/guarded.yml" > "$BATS_TEST_TMPDIR/multiple.yml"
    cat >> "$BATS_TEST_TMPDIR/multiple.yml" <<'YAML'
  other:
    runs-on:
      - self-hosted
      - maquilinux
    steps:
      - run: ./mql ci build-rpms
YAML
    run check_fork_guard "$BATS_TEST_TMPDIR/multiple.yml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"job other needs"* ]]
    [[ "$output" != *"job build needs"* ]]
}

@test "a workflow without pull_request needs no fork guard" {
    sed 's/pull_request:/workflow_dispatch:/' "$FIXTURES/unguarded.yml" > "$BATS_TEST_TMPDIR/manual.yml"
    run check_fork_guard "$BATS_TEST_TMPDIR/manual.yml"
    [ "$status" -eq 0 ]
}

@test "every pull_request self-hosted job excludes forks and no workflow uses pull_request_target" {
    local f report="" out
    for f in "$WF"/*.yml; do
        out="$(check_fork_guard "$f")" || report+="$out"$'\n'
    done
    echo "$report"
    [ -z "$report" ]
}

@test "forks still get pull_request lint on a GitHub-hosted runner" {
    grep -qE '^  pull_request:' "$WF/lint.yml"
    grep -qE '^[[:space:]]+runs-on: ubuntu-latest[[:space:]]*$' "$WF/lint.yml"
    ! grep -q 'self-hosted' "$WF/lint.yml"
}
