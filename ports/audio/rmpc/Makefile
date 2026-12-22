COMMENT =	terminal MPD client with album art

DIST_TUPLE =	github mierak rmpc v0.12.0 .

CATEGORIES =	audio

HOMEPAGE =	https://github.com/mierak/rmpc

# BSD-3-Clause
PERMIT_PACKAGE =	Yes

WANTLIB +=	${MODCARGO_WANTLIB} m

MODULES =	devel/cargo

CONFIGURE_STYLE =	cargo

MODCARGO_INSTALL_TARGET_PATHS =	rmpc

NO_TEST =	Yes

.include "crates.inc"

.include <bsd.port.mk>
