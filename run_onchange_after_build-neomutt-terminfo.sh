#!/bin/sh
# neomutt's theme uses #rrggbb colours, which ncurses only accepts when the
# terminfo entry has 2^24 colours. The stock *-direct entries use colon SGR,
# which many terminals ignore, so build semicolon variants like ted's
# modules/mail/neomutt does. bin/neomutt picks one.
set -eu

src=$(mktemp)
trap 'rm -f "$src"' EXIT

cat > "$src" <<'EOF'
neomutt-direct|neomutt truecolor with semicolon SGR,
	use=xterm-256color,
	colors#0x1000000,
	pairs#0x10000,
	setaf=\E[%?%p1%{8}%<%t3%p1%d%e%p1%{16}%<%t9%p1%{8}%-%d%e38;2;%p1%{65536}%/%d;%p1%{256}%/%{255}%&%d;%p1%{255}%&%d%;m,
	setab=\E[%?%p1%{8}%<%t4%p1%d%e%p1%{16}%<%t10%p1%{8}%-%d%e48;2;%p1%{65536}%/%d;%p1%{256}%/%{255}%&%d;%p1%{255}%&%d%;m,
neomutt-direct-tmux|neomutt truecolor for tmux with semicolon SGR,
	use=tmux-256color,
	colors#0x1000000,
	pairs#0x10000,
	setaf=\E[%?%p1%{8}%<%t3%p1%d%e%p1%{16}%<%t9%p1%{8}%-%d%e38;2;%p1%{65536}%/%d;%p1%{256}%/%{255}%&%d;%p1%{255}%&%d%;m,
	setab=\E[%?%p1%{8}%<%t4%p1%d%e%p1%{16}%<%t10%p1%{8}%-%d%e48;2;%p1%{65536}%/%d;%p1%{256}%/%{255}%&%d;%p1%{255}%&%d%;m,
EOF

tic -x -o "$HOME/.terminfo" "$src"
