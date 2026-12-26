#!/usr/bin/env bash
# lib/lint.sh - Policy lints for Maqui Linux packages
#
# `mql lint fhs` checks built RPM file lists against the Debian filesystem
# hierarchy rules Maqui follows (Debian Policy 9.1.1, on top of FHS 3.0):
#   FHS-USR-LIB64  no files under /usr/lib64
#   FHS-LIB64      only the dynamic linker may live under /lib64
#   FHS-TRIPLET    a package installs only into its own architecture triplet
#   FHS-LIB32      no files under /lib32 or /usr/lib32 (Maqui uses the i386 triplet)
# /usr/libexec is permitted by FHS 3.0 and is not flagged.
#
# The rules follow the architecture table of lib/arch.sh: the library
# directories, the dynamic linker and the triplets come from it. A fork
# that adds a row to the table gets the rules of its architecture without
# a change in this file.

source "$MQL_PROJECT_ROOT/lib/common.sh"

# Load the architecture table: the filesystem rules follow it
source "$MQL_PROJECT_ROOT/lib/arch.sh"

# lint_loaders
# The dynamic loaders of the table: the only files allowed to live in the
# 64 bit library directory.
lint_loaders() {
    local a loader
    while IFS= read -r a; do
        [[ -n "$a" ]] || continue
        loader="$(arch_loader "$a" 2>/dev/null || true)"
        [[ -n "$loader" ]] || continue
        printf '%s\n' "$loader"
    done < <(arch_list)
}

# lint_foreign_triplets <arch>
# The GNU triplets an architecture must not install into: the triplets of
# the other architectures of the table. An architecture that is not in the
# table (noarch, an architecture of another distribution) has none.
lint_foreign_triplets() {
    local arch="${1-}" own other
    own="$(arch_canonical "$arch" 2>/dev/null)" || return 0
    while IFS= read -r other; do
        [[ -n "$other" ]] || continue
        if [[ "$other" == "$own" ]]; then
            continue
        fi
        arch_triplet "$other" 2>/dev/null || true
    done < <(arch_list)
}

# fhs_violations <arch>
# Reads one path per line on stdin; prints "<RULE>: <path>" per violation.
fhs_violations() {
    local arch="$1" dir64 dir32 loaders foreign path triplet
    dir64="$(arch_multilib_lib_dir 64)"
    dir32="$(arch_multilib_lib_dir 32)"
    loaders=" $(lint_loaders | tr '\n' ' ')"
    foreign="$(lint_foreign_triplets "$arch")"

    while IFS= read -r path; do
        [[ -n "$path" && "$path" != "(contains no files)" ]] || continue
        case "$path" in
            "/usr/$dir64"/*)
                echo "FHS-USR-LIB64: $path" ;;
            "/$dir64"/*)
                [[ "$loaders" == *" $path "* ]] || echo "FHS-LIB64: $path" ;;
            "/$dir32"/*|"/usr/$dir32"/*)
                echo "FHS-LIB32: $path" ;;
        esac
        for triplet in $foreign; do
            case "$path" in
                "/usr/lib/$triplet"|"/usr/lib/$triplet/"*|"/lib/$triplet"|"/lib/$triplet/"*)
                    echo "FHS-TRIPLET: $path" ;;
            esac
        done
    done
}

# lint_fhs [rpm...]
# Defaults to every RPM under $MQL_PROJECT_ROOT/RPMS. Exit 1 on any violation.
lint_fhs() {
    if ! command -v rpm &>/dev/null; then
        log_error "lint fhs needs 'rpm' on PATH (on NixOS: nix shell nixpkgs#rpm)"
        return 2
    fi

    local rpms=("$@")
    if [[ ${#rpms[@]} -eq 0 ]]; then
        shopt -s nullglob
        rpms=("$MQL_PROJECT_ROOT"/RPMS/*/*.rpm)
        shopt -u nullglob
    fi
    if [[ ${#rpms[@]} -eq 0 ]]; then
        log_error "No RPMs to lint"
        return 2
    fi

    local count=0 rpm_file arch line
    for rpm_file in "${rpms[@]}"; do
        arch=$(rpm -qp --qf '%{ARCH}' "$rpm_file")
        while IFS= read -r line; do
            echo "$(basename "$rpm_file"): $line"
            count=$((count + 1))
        done < <(rpm -qlp "$rpm_file" | fhs_violations "$arch")
    done

    echo "lint fhs: ${#rpms[@]} package(s), $count violation(s)"
    [[ $count -eq 0 ]]
}

# ============================================================================
# lint endpoints: public names never name machines (ODD distro-quality-stack S10)
#   EP-HOST     mDNS machine names (*.local); the name is not printed
#   EP-LEGACY   legacy public domains (MQL_LINT_LEGACY_DOMAINS); use canonical names
#   EP-PRIVATE  patterns from MQL_LINT_PRIVATE_PATTERNS, set only in mql.local or
#               CI variables; matches are not printed (the repository is public)
# ============================================================================

# Paths excluded from the default scan: history, design records, lint fixtures.
readonly LINT_ENDPOINTS_EXCLUDE='^(openspec|sdd|\.sdd|specs|odd)/|^tests/lint-endpoints\.bats$'

# endpoint_violations <file>
endpoint_violations() {
    local file="$1" d p re
    local host_re='\b[A-Za-z0-9-]+\.local\b'
    local polkit_guard='[[:space:]]*subject\.local[[:space:]]*==[[:space:]]*true[[:space:]]*&&[[:space:]]*'
    # Match the entire bare guard in rules files so grep emits it instead of
    # the property name. Lines with URLs, comments, or other code still get scanned.
    if [[ "$file" == *.rules ]]; then
        host_re="^${polkit_guard}$|$host_re"
    fi
    grep -noIE "$host_re" "$file" 2>/dev/null \
        | grep -vE ":(mql\.local|${polkit_guard})$" | cut -d: -f1 | sort -un \
        | sed "s|^|$file:|; s|$|: EP-HOST|" || true

    # Lines that configure this lint (MQL_LINT_*) name the legacy domains on purpose.
    local skip
    skip=" $( (grep -nE '^MQL_LINT_' "$file" 2>/dev/null || true) | cut -d: -f1 | tr '\n' ' ') "
    for d in ${MQL_LINT_LEGACY_DOMAINS:-glats.org}; do
        re="(^|[^@A-Za-z0-9.-])([A-Za-z0-9-]+\.)*${d//./\\.}"
        grep -noIE "$re" "$file" 2>/dev/null \
            | awk -F: -v skip="$skip" 'index(skip, " " $1 " ") == 0' \
            | sed -E "s|^([0-9]+):[^A-Za-z0-9]?|$file:\1: EP-LEGACY: |" | sort -u || true
    done

    for p in ${MQL_LINT_PRIVATE_PATTERNS:-}; do
        grep -nIE "$p" "$file" 2>/dev/null | cut -d: -f1 \
            | sed "s|^|$file:|; s|$|: EP-PRIVATE|" || true
    done
}

# lint_parse_args [--report] [file...]
# Sets LINT_REPORT (0|1) and LINT_FILES. Unknown options and missing files
# fail, so a typo can never produce a false green.
lint_parse_args() {
    LINT_REPORT=0
    LINT_FILES=()
    local arg
    for arg in "$@"; do
        case "$arg" in
            --report) LINT_REPORT=1 ;;
            -*) log_error "Unknown option: $arg"; return 2 ;;
            *)
                if [[ ! -f "$arg" ]]; then
                    log_error "No such file: $arg"
                    return 2
                fi
                LINT_FILES+=("$arg")
                ;;
        esac
    done
}

# ============================================================================
# lint spec: Maqui spec conventions (agent_docs/spec-conventions.md)
#   SPEC-RELEASE    Release is N.m<YY><M> with optional %{?dist}, from MQL_RELEASEVER
#   SPEC-DEBUG      debug packages disabled: %define|%global debug_package %{nil}
#   SPEC-LICENSE    License: field present
#   SPEC-CHANGELOG  %changelog section present
#   SPEC-SERVICE    raw rc-update/rc-service in a scriptlet; use %maqui_service_*
# ============================================================================

# RPM section headers. The name must be followed by the end of the line or by
# a space, so %post does not match %postun and %maqui_service_enable is not
# mistaken for a header.
readonly LINT_SPEC_SECTIONS='^%(description|prep|build|install|check|clean|pretrans|posttrans|preun|postun|triggerin|triggerun|triggerpostun|verifyscript|pre|post|files|changelog|package|sepolicy|setup|conf)([^a-zA-Z_]|$)'

# Scriptlet sections: the only places where a service command may run.
readonly LINT_SPEC_SCRIPTLETS='^%(pretrans|posttrans|triggerin|triggerun|triggerpostun|verifyscript|preun|postun|pre|post)([^a-zA-Z_]|$)'

# spec_violations <spec> <tag>
spec_violations() {
    local spec="$1" tag="$2" release nrel
    nrel=$(grep -cE '^Release:' "$spec" || true)
    release=$(sed -nE 's/^Release:[[:space:]]*//p' "$spec" | head -1 | sed -E 's/[[:space:]]+$//')
    if [[ $nrel -gt 1 ]]; then
        echo "SPEC-RELEASE: duplicate Release headers ($nrel)"
    elif [[ ! "$release" =~ ^[0-9]+\.${tag}(%\{\?dist\})?$ ]]; then
        echo "SPEC-RELEASE: ${release:-<missing>} (want N.${tag})"
    fi
    grep -qE '^%(define|global)[[:space:]]+debug_package[[:space:]]+%\{nil\}' "$spec" \
        || echo "SPEC-DEBUG: missing '%global debug_package %{nil}'"
    grep -qE '^License:' "$spec" || echo "SPEC-LICENSE: missing License field"
    grep -qE '^%changelog' "$spec" || echo "SPEC-CHANGELOG: missing %changelog"

    # A raw rc-update/rc-service call in a scriptlet locks the spec to one
    # init system. Specs must call the %maqui_service_* macros instead
    # (packages/maquilinux-macros/sources/macros.maquilinux-service). Text outside a scriptlet
    # (%description, %changelog, %install) only describes the package and is
    # left alone.
    awk -v sections="$LINT_SPEC_SECTIONS" -v scriptlets="$LINT_SPEC_SCRIPTLETS" '
        $0 ~ sections {
            inside = ($0 ~ scriptlets)
            if (inside) {
                match($0, /^%[a-zA-Z_]+/)
                section = substr($0, RSTART + 1, RLENGTH - 1)
                reported = 0
            }
            next
        }
        inside && !reported {
            line = $0
            sub(/^[[:space:]]+/, "", line)
            if (line == "" || line ~ /^#/) next
            cmd = ""
            if (line ~ /(^|[^a-zA-Z0-9_-])rc-update([^a-zA-Z0-9_-]|$)/) cmd = "rc-update"
            else if (line ~ /(^|[^a-zA-Z0-9_-])rc-service([^a-zA-Z0-9_-]|$)/) cmd = "rc-service"
            if (cmd != "") {
                reported = 1
                printf "SPEC-SERVICE: raw %s in %%%s (use %%maqui_service_*)\n", cmd, section
            }
        }
    ' "$spec"
}

# ============================================================================
# lint spec: architecture portability (a warning, never a violation)
#   SPEC-ARCH  a literal architecture name, triplet or library directory
#              where the macros of the architecture apply (%{_arch},
#              %{_target_cpu}, %{_libdir}). A spec that names them is
#              portable only by accident: a fork that adds an architecture
#              has to edit it.
#
# The rule is a warning: `lint spec` is blocking in CI, so the rule never
# changes its exit status and never counts as a violation.
# ============================================================================

# spec_arch_patterns
# The names the rule looks for, taken from the architecture table: the
# triplets first (the most specific name), then the architecture names and
# the library directories of every row (except plain lib). Every pattern
# carries the macro that replaces it; duplicates keep their first hint.
spec_arch_patterns() {
    local a triplet dir
    {
        while IFS= read -r a; do
            [[ -n "$a" ]] || continue
            triplet="$(arch_triplet "$a" 2>/dev/null || true)"
            [[ -n "$triplet" ]] || continue
            printf '%s|take the triplet from the macros of the architecture (%%{_arch}, %%{_target_cpu})\n' \
                "$triplet"
        done < <(arch_list)
        while IFS= read -r a; do
            [[ -n "$a" ]] || continue
            printf '%s|use %%{_arch} or %%{_target_cpu}\n' "$a"
        done < <(arch_list)
        # Reverse order puts a directory before any prefix of it, so a fork
        # directory is named in full instead of matching a shorter directory.
        while IFS= read -r a; do
            [[ -n "$a" ]] || continue
            dir="$(arch_lib_dir "$a" 2>/dev/null || true)"
            [[ -n "$dir" && "$dir" != lib ]] || continue
            printf '%s\n' "$dir"
        done < <(arch_list) | LC_ALL=C sort -ru | while IFS= read -r dir; do
            printf '%s|use %%{_libdir}\n' "$dir"
        done
    } | awk -F '|' '!seen[$1]++'
}

# spec_arch_warnings <spec>
# Prints "<line>: SPEC-ARCH: <detail>" for every literal architecture name
# of the spec. The names a spec may spell out on purpose are left alone:
# the comments, the changelog, the architecture restrictions and the
# conditionals on the architecture.
spec_arch_warnings() {
    local spec="$1" patterns
    patterns="$(spec_arch_patterns)"
    [[ -n "$patterns" ]] || return 0
    awk -v patterns="$patterns" '
        BEGIN {
            n = split(patterns, list, "\n")
            for (i = 1; i <= n; i++) {
                p = index(list[i], "|")
                name[i] = substr(list[i], 1, p - 1)
                hint[i] = substr(list[i], p + 1)
            }
            depth = 0
            arch_depth = 0
        }
        # the changelog records the past, it does not build anything
        /^[[:space:]]*%changelog/ { changelog = 1; next }
        changelog { next }
        {
            line = $0
            # a comment, the whole line or its tail
            if (match(line, /(^|[[:space:]])#/)) {
                line = substr(line, 1, RSTART + RLENGTH - 2)
            }
            trimmed = line
            sub(/^[[:space:]]+/, "", trimmed)
            if (trimmed == "") next

            # the conditionals of the spec, and the one on the architecture
            if (trimmed ~ /^%(if|ifdef|ifndef|ifarch|ifnarch)([[:space:]]|$)/) {
                depth++
                if (trimmed ~ /^%(ifarch|ifnarch)([[:space:]]|$)/ ||
                    (trimmed ~ /^%if([[:space:]]|$)/ && trimmed ~ /%\{_(target_cpu|arch)\}/)) {
                    arch_depth = depth
                }
            }
            if (trimmed ~ /^%endif([[:space:]]|$)/) {
                depth--
                if (depth < arch_depth) arch_depth = 0
            }
            # a conditional on the architecture names it on purpose
            if (arch_depth > 0 && depth >= arch_depth) next

            # the restrictions of a spec name the architectures on purpose
            if (trimmed ~ /^(ExclusiveArch|ExcludeArch|BuildArch)[[:space:]]*:/) next

            for (i = 1; i <= n; i++) {
                if (name[i] != "" && index(line, name[i]) > 0) {
                    printf "%d: SPEC-ARCH: literal %s; %s\n", NR, name[i], hint[i]
                    break
                }
            }
        }
    ' "$spec"
}

# lint_spec [--report] [spec...]
# Defaults to specs under packages/ and SPECS/. Exit 1 on any violation unless --report.
lint_spec() {
    lint_parse_args "$@" || return 2
    local specs=("${LINT_FILES[@]}")
    if [[ ${#specs[@]} -eq 0 ]]; then
        mapfile -t specs < <(mql_list_spec_files "$MQL_PROJECT_ROOT")
    fi

    # 26.4 -> m264; 26.10 -> m2610
    local tag="m${MQL_RELEASEVER:-26.4}"
    tag="${tag//./}"

    local count=0 warned=0 spec line
    for spec in "${specs[@]}"; do
        while IFS= read -r line; do
            echo "$(basename "$spec"): $line"
            count=$((count + 1))
        done < <(spec_violations "$spec" "$tag")
        # The warnings come after the violations of the spec: they never
        # change the count of the violations and never the exit status.
        while IFS= read -r line; do
            echo "$(basename "$spec"):$line"
            warned=$((warned + 1))
        done < <(spec_arch_warnings "$spec")
    done

    if [[ $warned -gt 0 ]]; then
        echo "lint spec: ${#specs[@]} spec(s), $count violation(s), $warned warning(s)"
    else
        echo "lint spec: ${#specs[@]} spec(s), $count violation(s)"
    fi
    [[ $LINT_REPORT -eq 1 || $count -eq 0 ]]
}

# ============================================================================
# lint docs: repository paths cited in agent docs must exist
#   DOC-PATH  a backticked repo path (agent_docs/, docs/, lib/, scripts/,
#             packages/, SPECS/, SOURCES/, tests/, odd/, .github/) that does
#             not exist. Globs and <placeholders> are skipped.
# ============================================================================

readonly LINT_DOC_ROOTS='(agent_docs|docs|lib|scripts|packages|SPECS|SOURCES|tests|odd|\.github)/'

# doc_violations <file>
doc_violations() {
    local file="$1" n path
    while IFS=: read -r n path; do
        [[ "$path" == *[\*\?\[\<\>\$\{]* ]] && continue
        [[ -e "$MQL_PROJECT_ROOT/$path" ]] || echo "$file:$n: DOC-PATH: $path"
    done < <(grep -noE "\`${LINT_DOC_ROOTS}[^\` ]+\`" "$file" 2>/dev/null \
        | sed -E 's/`//g' | grep -E "^[0-9]+:${LINT_DOC_ROOTS}" || true)
}

# lint_docs [--report] [file...]
# Defaults to AGENTS.md, CONTRIBUTING.md, README.md, agent_docs/, docs/,
# and .opencode/agents/.
lint_docs() {
    lint_parse_args "$@" || return 2
    local files=("${LINT_FILES[@]}")
    if [[ ${#files[@]} -eq 0 ]]; then
        mapfile -t files < <(git -C "$MQL_PROJECT_ROOT" ls-files \
            AGENTS.md CONTRIBUTING.md README.md 'agent_docs/*.md' 'docs/*.md' \
            '.opencode/agents/*.md' \
            | sed "s|^|$MQL_PROJECT_ROOT/|")
    fi

    local count=0 line f
    for f in "${files[@]}"; do
        while IFS= read -r line; do
            echo "${line#"$MQL_PROJECT_ROOT"/}"
            count=$((count + 1))
        done < <(doc_violations "$f")
    done

    echo "lint docs: ${#files[@]} file(s), $count violation(s)"
    [[ $LINT_REPORT -eq 1 || $count -eq 0 ]]
}

# lint_endpoints [--report] [file...]
# Defaults to git-tracked files minus LINT_ENDPOINTS_EXCLUDE. Exit 1 on any
# violation unless --report.
lint_endpoints() {
    lint_parse_args "$@" || return 2
    local report=$LINT_REPORT files=("${LINT_FILES[@]}")

    # A broken private pattern must fail the gate, never pass it silently.
    local p rc
    for p in ${MQL_LINT_PRIVATE_PATTERNS:-}; do
        rc=0
        grep -qE "$p" </dev/null 2>/dev/null || rc=$?
        if [[ $rc -gt 1 ]]; then
            log_error "Invalid pattern in MQL_LINT_PRIVATE_PATTERNS (entry hidden)"
            return 2
        fi
    done

    if [[ ${#files[@]} -eq 0 ]]; then
        mapfile -t files < <(git -C "$MQL_PROJECT_ROOT" ls-files \
            | grep -vE "$LINT_ENDPOINTS_EXCLUDE" | sed "s|^|$MQL_PROJECT_ROOT/|")
    fi

    local count=0 line f
    for f in "${files[@]}"; do
        [[ -f "$f" ]] || continue
        while IFS= read -r line; do
            echo "${line#"$MQL_PROJECT_ROOT"/}"
            count=$((count + 1))
        done < <(endpoint_violations "$f")
    done

    echo "lint endpoints: ${#files[@]} file(s), $count violation(s)"
    [[ $report -eq 1 || $count -eq 0 ]]
}

mql_lint() {
    local subcmd="${1:-}"
    shift || true
    case "$subcmd" in
        fhs) lint_fhs "$@" ;;
        endpoints) lint_endpoints "$@" ;;
        spec) lint_spec "$@" ;;
        docs) lint_docs "$@" ;;
        *)
            log_error "Unknown lint subcommand: ${subcmd:-<none>} (available: fhs, spec, docs, endpoints)"
            return 1
            ;;
    esac
}
