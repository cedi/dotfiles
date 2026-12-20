# Lazy stub: `git-tool shell-init fish` defines the real `gt` (a wrapper that
# lets git-tool change this shell's directory, e.g. `gt root`, `gt wt cd`). It
# only runs on first use; sourcing its output replaces this stub.
function gt --wraps git-tool --description "Git-Tool shell integration (lazy)"
    if not type -q git-tool
        echo "gt: git-tool not found in PATH" >&2
        return 127
    end

    functions -e gt
    git-tool shell-init fish --full | source

    # Releases before v3.12 don't define `gt`; fall back to calling git-tool.
    if not functions -q gt
        function gt --wraps git-tool
            command git-tool $argv
        end
    end

    gt $argv
end
