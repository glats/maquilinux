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

    # Marker of the RPM publish path: the repository sync flags of the RPM
    # tree push. The ISO and rootfs publishers use "rsync -avz" instead.
    #
    # The marker moved out of the workflow into the builder when the workflow
    # became a thin caller: the publish of the RPM tree now lives in
    # lib/ci.sh. The search therefore covers the workflows and the builder,
    # so that there is still exactly one RPM publish path.
    RPM_PUBLISH_MARKER="rsync -rlDvz"

    # The builder that holds the publish path.
    BUILDER="lib/ci.sh"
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

@test "exactly one workflow triggers on SPECS/*.spec, and it is build-rpms-v2.yml" {
    local f
    local hits=()
    while IFS= read -r f; do
        if trigger_paths "$f" | grep -qxF 'push|SPECS/*.spec' \
           || trigger_paths "$f" | grep -qxF 'pull_request|SPECS/*.spec'; then
            hits+=("$(basename "$f")")
        fi
    done < <(workflow_files)
    echo "workflows with a SPECS/*.spec trigger: ${#hits[@]} [${hits[*]}]"
    [ "${#hits[@]}" -eq 1 ]
    [ "${hits[0]}" = "$CURRENT" ]
}

@test "exactly one RPM publish path exists, and it belongs to the build-rpms job" {
    local f
    local hits=()
    while IFS= read -r f; do
        if grep -qF "$RPM_PUBLISH_MARKER" "$f"; then
            hits+=("$(basename "$f")")
        fi
    done < <(workflow_files)

    if [ -f "$ROOT/$BUILDER" ] && grep -qF "$RPM_PUBLISH_MARKER" "$ROOT/$BUILDER"; then
        hits+=("$BUILDER")
    fi

    echo "files with the RPM publish marker: ${#hits[@]} [${hits[*]}]"
    [ "${#hits[@]}" -eq 1 ]
    [ "${hits[0]}" = "$BUILDER" ]

    # The publish path must be the one of the build-rpms job.
    awk '
        /^ci_publish_rpms\(\)/ { in_job = 1 }
        in_job && /rsync -rlDvz/ { found = 1 }
        in_job && /^}/ { in_job = 0 }
        END { exit(found ? 0 : 1) }
    ' "$ROOT/$BUILDER"
}

@test "build-rpms-v2.yml triggers on source-only changes too" {
    local trigger path
    for trigger in push pull_request; do
        for path in 'SPECS/*.spec' 'SOURCES/*'; do
            trigger_paths "$WF/$CURRENT" | grep -qxF "$trigger|$path" || {
                echo "build-rpms-v2.yml does not trigger on $trigger $path"
                return 1
            }
        done
    done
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
