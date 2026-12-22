COMMENT =	terminal file manager with async I/O and image previews

V =		26.9.1
DIST_TUPLE =	github sxyazi yazi v${V} .
# yazi patches ratatui-core with a fork for wide-cell buffer diffs
RATATUI =	dde5e05eccfe5b7cb7712b4bdf76edd0c2cd1f25
DIST_TUPLE +=	github yazi-rs ratatui ${RATATUI} ../ratatui

CATEGORIES =	sysutils

HOMEPAGE =	https://yazi-rs.github.io

# MIT
PERMIT_PACKAGE =	Yes

WANTLIB +=	${MODCARGO_WANTLIB} m

MODULES =	devel/cargo

CONFIGURE_STYLE =	cargo

MODCARGO_INSTALL_TARGET_PATHS =	yazi-fm yazi-cli

NO_TEST =	Yes

post-extract:
	sed -i -e 's|^ratatui-core = { git = .*|ratatui-core = { path = "../ratatui/ratatui-core" }|' \
		${WRKSRC}/Cargo.toml
	sed -i -e '/^source = "git+https:\/\/github.com\/yazi-rs\/ratatui.git/d' \
		${WRKSRC}/Cargo.lock

.include "crates.inc"

.include <bsd.port.mk>
