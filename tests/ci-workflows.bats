#!/usr/bin/env bats
# CI workflow invariants (ODD distro-quality-stack T15): the repository has a
# single RPM build workflow, and no workflow calls a workflow file that does
# not exist.
#
# The checks are text-only and offline: the workflows are read as plain text,
# so they run on any host without a YAML parser, a runner or network access.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    WF="$ROOT/.github/workflows"

    # The v1 build workflow, retired in T15. It must not exist and it must
    # never be called by a runnable workflow. It may still be named in a
    # comment as history, but only as a retirement note.
    RETIRED="build-rpms.yml"

    # The surviving build workflow.
    CURRENT="build-rpms-v2.yml"

}

# All workflow files, sorted by name.
workflow_files() {
    find "$WF" -maxdepth 1 -type f -name '*.yml' | LC_ALL=C sort
}

# Prints "<trigger>|<path>" for every path filter of the push and
# pull_request triggers of a workflow file. The 'on:' block is read as text:
# a trigger key at two-space indent, an optional 'paths:' list, and the
# list entries below it.
trigger_paths() {
    awk '
        /^[^[:space:]#]/ {
            if ($0 ~ /^on:[[:space:]]*$/) { seen_on = 1; next }
            # A top-level key ends the "on:" block.
            if (seen_on) { exit }
            next
        }
        !seen_on { next }
        /^  [A-Za-z_][A-Za-z0-9_-]*:/ {
            trigger = $0
            sub(/^  /, "", trigger)
            sub(/:.*$/, "", trigger)
            in_paths = 0
            next
        }
        /^    paths:/ { in_paths = 1; next }
        /^    [^[:space:]]/ { in_paths = 0 }
        in_paths && /^      -/ {
            item = $0
            sub(/^      -[[:space:]]*/, "", item)
            gsub(/["'"'"']/, "", item)
            print trigger "|" item
        }
    ' "$1"
}

# The leading comment block of a workflow file.
header_of() {
    awk '/^#/ { print; next } { exit }' "$1"
}

@test "the retired v1 build workflow does not exist" {
    [ ! -e "$WF/$RETIRED" ]
    [ -f "$WF/$CURRENT" ]
}

@test "only build-rpms-v2.yml triggers on package specs" {
    local f
    local hits=()
    while IFS= read -r f; do
        if trigger_paths "$f" | grep -qxF 'push|packages/*/*.spec' \
           || trigger_paths "$f" | grep -qxF 'pull_request|packages/*/*.spec'; then
            hits+=("$(basename "$f")")
        fi
    done < <(workflow_files)
    echo "workflows with a package spec trigger: ${#hits[@]} [${hits[*]}]"
    [ "${#hits[@]}" -eq 1 ]
    [ "${hits[0]}" = "$CURRENT" ]
}

@test "RPM builds reject publish mode even when no packages are selected" {
    run "$ROOT/mql" ci build-rpms --mode publish --plan
    [ "$status" -eq 2 ]
}

@test "a push to master runs lint without running the shared RPM builder" {
    [ -z "$(trigger_paths "$WF/$CURRENT" | grep '^push|' || true)" ]
    grep -qxF '    branches: [master]' "$WF/lint.yml"
}

@test "source-only pull requests run spec validation" {
    for path in 'packages/*/*.spec' 'packages/*/sources/**'; do
        trigger_paths "$WF/$CURRENT" | grep -qxF "pull_request|$path"
    done
}

@test "CI selects package owners of source changes once and omits removed specs" {
    cd "$BATS_TEST_TMPDIR"
    git init -q
    git config user.email test@example.org
    git config user.name Test
    git config commit.gpgsign false
    mkdir -p packages/{alpha,beta,old}/sources
    touch packages/{alpha/alpha,beta/beta,old/old}.spec
    git add packages
    git commit -qm baseline
    rm packages/old/old.spec
    touch packages/{alpha,beta}/sources/fix.patch
    echo 'Name: beta' > packages/beta/beta.spec
    git add packages
    git commit -qm update
    run bash -c 'MQL_PROJECT_ROOT=$1; source "$1/lib/ci.sh"; MQL_PROJECT_ROOT=$PWD; ci_changed_specs' _ "$ROOT"
    [ "$status" -eq 0 ]
    [ "$output" = alpha,beta ]
}

@test "every workflow that calls another workflow names an existing file" {
    local f ref
    local missing=()
    while IFS= read -r f; do
        while IFS= read -r ref; do
            [ -n "$ref" ] || continue
            [ -f "$WF/$ref" ] || missing+=("$(basename "$f") -> $ref")
        done < <(grep -oE 'uses:[[:space:]]*\./\.github/workflows/[A-Za-z0-9._-]+\.yml' "$f" \
                 | sed -E 's#.*\./\.github/workflows/##' | LC_ALL=C sort -u)
    done < <(workflow_files)
    echo "dangling workflow calls: ${#missing[@]} [${missing[*]}]"
    [ "${#missing[@]}" -eq 0 ]
}

@test "the retired workflow is only mentioned as retired" {
    local f line
    while IFS= read -r f; do
        while IFS= read -r line; do
            case "$line" in
                *"uses:"*"$RETIRED"*)
                    echo "call to the retired workflow: $(basename "$f"): $line"
                    return 1
                    ;;
            esac
            printf '%s\n' "$line" | grep -qi 'retired' || {
                echo "mention of the retired workflow that is not a retirement note: $(basename "$f"): $line"
                return 1
            }
        done < <(grep -nF "$RETIRED" "$f" || true)
    done < <(workflow_files)
}

@test "the build-rpms-v2.yml header names the retired workflow only as retired" {
    local header line
    header="$(header_of "$WF/$CURRENT")"

    if printf '%s\n' "$header" | grep -qi 'replaces the inline build loop'; then
        echo "the header still claims to replace the inline build loop of the retired workflow"
        return 1
    fi

    while IFS= read -r line; do
        [ -n "$line" ] || continue
        printf '%s\n' "$line" | grep -qi 'retired' || {
            echo "header mention of the retired workflow that is not a retirement note: $line"
            return 1
        }
    done < <(printf '%s\n' "$header" | grep -F "$RETIRED" || true)

    printf '%s\n' "$header" | grep -qi 'T15' || {
        echo "the header does not name the retirement task T15"
        return 1
    }

    printf '%s\n' "$header" | grep -qi 'only RPM build workflow' || {
        echo "the header does not say this is the only RPM build workflow"
        return 1
    }
}
