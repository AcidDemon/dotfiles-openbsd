COMMENT =	TOML toolkit and formatter

DIST_TUPLE =	github tamasfe taplo 0.10.0 .
PKGNAME =	taplo-0.10.0

CATEGORIES =	textproc

HOMEPAGE =	https://github.com/tamasfe/taplo

# MIT
PERMIT_PACKAGE =	Yes

WANTLIB +=	${MODCARGO_WANTLIB} m

MODULES =	devel/cargo

CONFIGURE_STYLE =	cargo
MODCARGO_INSTALL_TARGET_PATHS =	crates/taplo-cli

NO_TEST =	Yes

.include "crates.inc"

.include <bsd.port.mk>
