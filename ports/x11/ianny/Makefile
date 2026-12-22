COMMENT =	break reminder for Wayland compositors with idle notify

V =		2.1.3
DIST_TUPLE =	github zefr0x ianny v${V} .

CATEGORIES =	x11

HOMEPAGE =	https://github.com/zefr0x/ianny

# GPLv3
PERMIT_PACKAGE =	Yes

WANTLIB +=	${MODCARGO_WANTLIB} dbus-1 intl

MODULES =	devel/cargo

LIB_DEPENDS =	devel/gettext,-runtime \
		x11/dbus

CONFIGURE_STYLE =	cargo

NO_TEST =	Yes

post-install:
	${INSTALL_DATA_DIR} ${PREFIX}/share/applications
	${INSTALL_DATA} ${WRKSRC}/io.github.zefr0x.ianny.desktop \
		${PREFIX}/share/applications/

.include "crates.inc"

.include <bsd.port.mk>
