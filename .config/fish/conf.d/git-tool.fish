# Git tool config (persistent)
set -q GITTOOL_CONFIG; or set -x GITTOOL_CONFIG $XDG_CONFIG_HOME/git-tool/git-tool.yml

if not type -q git-tool
    return
end

# `gt` itself is a lazily loaded function (functions/gt.fish) and completions
# are autoloaded (completions/git-tool.fish), so nothing runs at shell startup.
abbr -a -- rr 'gt root'
abbr -a -- gto 'gt open shell gh:'
abbr -a -- gtc 'gt clone shell gh:'

abbr -a -- gtoc 'gt open shell gh:celonis/'
abbr -a -- gtcc 'gt clone shell gh:celonis/'

abbr -a -- gtos 'gt open shell gh:SpechtLabs/'
abbr -a -- gtcs 'gt clone shell gh:SpechtLabs/'
