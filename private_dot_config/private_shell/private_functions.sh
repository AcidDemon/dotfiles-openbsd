mkcd() { mkdir -p -- "$1" && cd -- "$1" || return; }

sless() { bat --color=always --style=plain --decorations=never --paging=never "$@" | less -R; }

function clone() {
    local output repo_dir
    # `command` so this resolves to ~/bin/clone rather than recursing into itself
    output="$(command clone -d "$REPOS" -u "$USER" -r "github.com" "$@" 2>&1 | tee /dev/tty)"
    repo_dir="$(echo "$output" | tail -n 1)"
    [[ -d "$repo_dir" ]] && cd "$repo_dir" || return 1
}

# Claude Code runs in the vmd guest. Without arguments it attaches to a tmux session that survives closing the terminal.
function claude() {
    local arg args=
    for arg in "$@"; do
        args="$args '$(printf '%s' "$arg" | sed "s/'/'\\\\''/g")'"
    done
    if [ $# -eq 0 ]; then
        # -u: ssh with a command skips /etc/profile, so the VM has no UTF-8 LANG and tmux would drop every non-ASCII glyph
        # ssh -t claude-vm tmux -u new-session -A -s claude claude
        ssh -t claude-vm '$HOME/.local/bin/herdr'
    elif [ -t 0 ]; then
        ssh -t claude-vm "claude$args"
    else
        ssh claude-vm "claude$args"
    fi
}

function pathappend() {
    declare arg
    for arg in "$@"; do
        test -d "$arg" || continue
        PATH=${PATH//":$arg:"/:}
        PATH=${PATH/#"$arg:"/}
        PATH=${PATH/%":$arg"/}
        export PATH="${PATH:+"$PATH:"}$arg"
    done
}

function pathprepend() {
    for arg in "$@"; do
        test -d "$arg" || continue
        PATH=${PATH//:"$arg:"/:}
        PATH=${PATH/#"$arg:"/}
        PATH=${PATH/%":$arg"/}
        export PATH="$arg${PATH:+":${PATH}"}"
    done
}

pathprepend \
    "$CARGO_HOME/bin" \
    "$GOBIN" \
    "$HOME/.local/bin"

pathappend \
    /usr/local/sbin \
    /usr/local/bin \
    /usr/sbin \
    /usr/bin \
    /sbin \
    /bin
