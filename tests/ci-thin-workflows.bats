#!/usr/bin/env bats
# Thin CI workflows (campaign ci-thin-workflows): every self-hosted workflow
# is a thin caller of the builder. A job checks out the repository, calls
# `./mql ci <job>` exactly once, and adds only the allowed GitHub-side glue.
#
# The checks are text-only and offline: the workflows are read as plain text,
# so they run on any host without a YAML parser, a runner or network access.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    WF="$ROOT/.github/workflows"
    FIXTURES="$ROOT/tests/fixtures/ci-thin"

    # The command a thin workflow may run: one call of the builder.
    #
    # The pattern lives in one variable, so the future Go binary can be added
    # here in one place, when its name is decided (docs/go-builder.md,
    # decision 1).
    ALLOWED_RUN_PATTERN='^[ \t]*([.]/)?mql[ \t]+ci[ \t]+[A-Za-z0-9][A-Za-z0-9_-]*([ \t].*)?$'

    # The actions a thin workflow may use.
    ALLOWED_USES_PATTERN='^(actions/checkout|actions/upload-artifact|actions/download-artifact|softprops/action-gh-release|actions/github-script)@'

    # The longest script of a github-script step.
    MAX_SCRIPT_LINES=10

    # The builder of the repository.
    MQL="$ROOT/mql"

    # The checker of a thin workflow. It reads the workflow as text and prints
    # one line per violation.
    THIN_CHECKER_AWK=$(cat <<'AWK'
# The checker of a thin CI workflow.
#
# The rules:
#   - a job that has steps calls the builder exactly once
#   - the run step is a single line that calls the builder
#   - a uses step is one of the allowed actions
#   - the script of a github-script step stays short
#   - the env map of a job or of a step is a plain mapping

function fail(msg) {
    printf "%s: %s\n", FILENAME, msg
    violations++
}

function is_plain_entry(text) {
    return text ~ /^[A-Za-z_][A-Za-z0-9_.-]*:[ \t]/ || text ~ /^[A-Za-z_][A-Za-z0-9_.-]*:[ \t]*$/
}

function flush_step() {
    if (step && github_script && script_lines > max_script_lines) {
        fail("the github-script step has " script_lines " lines, the maximum is " max_script_lines)
    }
    step = 0
    github_script = 0
    script_lines = 0
    in_script = 0
    in_with = 0
    in_env = 0
}

function flush_job() {
    if (job_done) {
        return
    }
    flush_step()
    if (job_has_steps) {
        if (run_steps == 0) {
            fail("the job " job " does not call the builder")
        } else if (run_steps > 1) {
            fail("the job " job " has " run_steps " run steps, it must have exactly one")
        }
    }
    job_done = 1
}

function check_run(value) {
    v = value
    sub(/^[ \t]+/, "", v)
    sub(/[ \t]+$/, "", v)
    if (v == "") {
        fail("a run step is empty")
        return
    }
    if (v ~ /^[|>]/ || v ~ /^[|>][-+]?[ \t]*$/) {
        fail("a run step uses a multi-line block, the call of the builder must be one line")
        return
    }
    if (v !~ allowed_run) {
        fail("a run step does not call the builder: " v)
        return
    }
    if (v ~ /;/ || v ~ /&&/ || v ~ /\|\|/) {
        fail("a run step must hold a single command: " v)
    }
}

function check_uses(value) {
    v = value
    sub(/^[ \t]+/, "", v)
    if (v ~ allowed_uses) {
        if (v ~ /^actions\/github-script@/) {
            github_script = 1
        }
        return
    }
    fail("a uses step is not on the allow-list: " v)
}

function handle_step_key(text) {
    if (text ~ /^[ \t]*$/ || text ~ /^[ \t]*#/) {
        return
    }
    key = text
    sub(/:.*$/, "", key)
    value = text
    sub(/^[^:]*:[ \t]*/, "", value)
    if (key == "run") {
        run_steps++
        check_run(value)
    } else if (key == "uses") {
        check_uses(value)
    } else if (key == "with") {
        in_with = 1
        in_env = 0
    } else if (key == "env") {
        in_env = 1
        in_with = 0
    }
}

function handle_step_child(text) {
    if (text ~ /^[ \t]*$/ || text ~ /^[ \t]*#/) {
        return
    }
    key = text
    sub(/:.*$/, "", key)
    if (in_with) {
        if (key == "script") {
            in_script = 1
            script_lines = 0
            value = text
            sub(/^[^:]*:[ \t]*/, "", value)
            if (value != "" && value !~ /^[|>][-+]?[ \t]*$/) {
                script_lines = 1
            }
        } else {
            in_script = 0
        }
        return
    }
    if (in_env) {
        if (!is_plain_entry(text)) {
            fail("an env entry is not a plain mapping: " text)
        }
    }
}

BEGIN {
    violations = 0
    in_jobs = 0
    in_steps = 0
    job = ""
    job_done = 1
    job_has_steps = 0
    run_steps = 0
    step = 0
    in_with = 0
    in_env = 0
    in_script = 0
    script_lines = 0
    github_script = 0
    job_section = ""
}

/^[^ \t#]/ {
    if ($0 ~ /^jobs:[ \t]*$/) {
        in_jobs = 1
        next
    }
    in_jobs = 0
    next
}

in_jobs && /^  [A-Za-z0-9_.-]+:[ \t]*$/ {
    flush_job()
    job = $0
    sub(/^  /, "", job)
    sub(/:.*$/, "", job)
    in_steps = 0
    job_has_steps = 0
    run_steps = 0
    job_done = 0
    job_section = ""
    next
}

in_jobs && /^    [A-Za-z0-9_.-]+:/ {
    flush_step()
    key = $0
    sub(/^    /, "", key)
    sub(/:.*$/, "", key)
    job_section = key
    if (key == "steps") {
        in_steps = 1
        job_has_steps = 1
        next
    }
    if (key == "uses") {
        # A job that calls another workflow has no steps of its own.
        in_steps = 0
        next
    }
    in_steps = 0
    next
}

in_jobs && in_steps && /^      - / {
    flush_step()
    step = 1
    handle_step_key(substr($0, 9))
    next
}

in_jobs && in_steps && step && /^        [^ \t#]/ {
    handle_step_key(substr($0, 9))
    next
}

in_jobs && in_steps && step && /^          [^ \t#]/ {
    handle_step_child(substr($0, 11))
    next
}

in_jobs && in_steps && step && /^            / {
    if (in_script && $0 !~ /^[ \t]*$/) {
        script_lines++
    }
    next
}

in_jobs && !in_steps && job_section == "env" && /^      [^ \t#]/ {
    if (!is_plain_entry(substr($0, 7))) {
        fail("a job env entry is not a plain mapping: " substr($0, 7))
    }
    next
}

END {
    flush_job()
    if (violations > 0) {
        exit 1
    }
}
AWK
)
}

# check_thin_workflow <file>
# Print the violations of a workflow. Returns 0 when there is none.
check_thin_workflow() {
    awk -v allowed_run="$ALLOWED_RUN_PATTERN" \
        -v allowed_uses="$ALLOWED_USES_PATTERN" \
        -v max_script_lines="$MAX_SCRIPT_LINES" \
        "$THIN_CHECKER_AWK" "$1"
}

# workflow_files
# Every workflow file, sorted by name.
workflow_files() {
    find "$WF" -maxdepth 1 -type f -name '*.yml' | LC_ALL=C sort
}

# is_self_hosted <file>
# True when the workflow runs on a self-hosted runner.
is_self_hosted() {
    grep -qE '^[[:space:]]*runs-on:.*self-hosted' "$1"
}

# workflow_jobs
# The jobs that the workflows call, sorted by name.
workflow_jobs() {
    grep -hoE '(\./)?mql ci [A-Za-z0-9][A-Za-z0-9_-]*' "$WF"/*.yml \
        | awk '{print $3}' | LC_ALL=C sort -u
}

# stub_dir
# A directory of stub commands. Every stub logs its call and does nothing.
stub_dir() {
    local dir="$BATS_TEST_TMPDIR/stubs"
    mkdir -p "$dir"

    local cmd
    for cmd in sudo mount umount chroot rsync createrepo_c jq ssh ssh-keyscan nix rpmsign rpmspec tar; do
        cat > "$dir/$cmd" <<STUB
#!/usr/bin/env bash
echo "$cmd \$*" >> "\$STUB_LOG"
exit 0
STUB
        chmod +x "$dir/$cmd"
    done

    printf '%s\n' "$dir"
}

@test "the checker accepts a thin workflow" {
    run check_thin_workflow "$FIXTURES/thin.yml"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "the checker rejects a multi-line run block" {
    run check_thin_workflow "$FIXTURES/multiline-run.yml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"multi-line"* ]]
}

@test "the checker rejects two run steps in one job" {
    run check_thin_workflow "$FIXTURES/two-run-steps.yml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"exactly one"* ]]
}

@test "the checker rejects a run step that does not call the builder" {
    run check_thin_workflow "$FIXTURES/foreign-run.yml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"does not call the builder"* ]]
}

@test "the checker rejects a uses step outside the allow-list" {
    run check_thin_workflow "$FIXTURES/foreign-uses.yml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"allow-list"* ]]
}

@test "the checker rejects a github-script step with a long script" {
    run check_thin_workflow "$FIXTURES/long-github-script.yml"
    [ "$status" -ne 0 ]
    [[ "$output" == *"github-script"* ]]
}

@test "every self-hosted workflow is a thin caller of the builder" {
    local f
    local report=""
    local count=0

    while IFS= read -r f; do
        is_self_hosted "$f" || continue
        count=$((count + 1))
        local out
        out="$(check_thin_workflow "$f")" || report+="$(basename "$f"): ${out}"$'\n'
    done < <(workflow_files)

    echo "$report"
    [ "$count" -gt 0 ]
    [ -z "$report" ]
}

@test "the lint workflow is not self-hosted, so it is not a thin caller" {
    [ -f "$WF/lint.yml" ]
    ! is_self_hosted "$WF/lint.yml"
}

@test "every job of a workflow is listed by mql ci --help" {
    run "$MQL" ci --help
    [ "$status" -eq 0 ]

    local job
    while IFS= read -r job; do
        [ -n "$job" ] || continue
        [[ "$output" == *"$job"* ]] || {
            echo "the job $job is not in the help of mql ci"
            return 1
        }
    done < <(workflow_jobs)
}

@test "every job of a workflow has a function in lib/ci.sh" {
    local job fn
    while IFS= read -r job; do
        [ -n "$job" ] || continue
        fn="ci_$(printf '%s' "$job" | tr '-' '_')"
        grep -q "^${fn}()" "$ROOT/lib/ci.sh" || {
            echo "the job $job has no function $fn in lib/ci.sh"
            return 1
        }
    done < <(workflow_jobs)
}

@test "an unknown job exits non-zero" {
    run "$MQL" ci no-such-job
    [ "$status" -ne 0 ]
}

@test "lib/ci.sh reads no GITHUB_ variable" {
    ! grep -q 'GITHUB_' "$ROOT/lib/ci.sh"
}

@test "lib/ci.sh holds no expression of a CI" {
    ! grep -qF '${{' "$ROOT/lib/ci.sh"
}

@test "the plan of every job runs without touching the system" {
    local job dir log extra
    for job in build-rpms iso merge-overlay publish-iso publish-rootfs; do
        dir="$(stub_dir)"
        log="$BATS_TEST_TMPDIR/stub-$job.log"
        : > "$log"

        extra=()
        if [ "$job" = "build-rpms" ]; then
            extra=(--specs openrc)
        fi

        run env PATH="$dir:$PATH" STUB_LOG="$log" "$MQL" ci "$job" --plan "${extra[@]}"
        [ "$status" -eq 0 ] || {
            echo "the plan of $job failed: $output"
            return 1
        }
        [[ "$output" == *"PLAN: $job"* ]] || {
            echo "the plan of $job says nothing about the job: $output"
            return 1
        }
        [[ "$output" == *"step="* ]] || {
            echo "the plan of $job has no step: $output"
            return 1
        }
        [ ! -s "$log" ] || {
            echo "the plan of $job ran a command:"
            cat "$log"
            return 1
        }
    done
}

@test "the outputs of a job are written as key=value lines" {
    local out="$BATS_TEST_TMPDIR/outputs.txt"
    : > "$out"

    run "$MQL" ci build-rpms --plan --specs openrc,bash --tag manual --output "$out"
    [ "$status" -eq 0 ]

    grep -qx 'specs=openrc,bash' "$out"
    grep -qx 'tag=manual' "$out"
}

@test "a flag of another job is a usage error" {
    run "$MQL" ci iso --backup-tag something
    [ "$status" -ne 0 ]
}
