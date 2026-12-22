COMMENT =	screenshot annotation tool

V =		0.23.1
DIST_TUPLE =	github Satty-org Satty v${V} .
PKGNAME =	satty-${V}

CATEGORIES =	graphics

HOMEPAGE =	https://satty-org.github.io/Satty/

# MPL-2.0
PERMIT_PACKAGE =	Yes

WANTLIB +=	${MODCARGO_WANTLIB} adwaita-1 fontconfig gdk_pixbuf-2.0 gio-2.0
WANTLIB +=	glib-2.0 gobject-2.0 gtk-4 m pango-1.0

MODULES =	devel/cargo

LIB_DEPENDS =	x11/gnome/libadwaita \
		x11/gtk+4

RUN_DEPENDS =	devel/desktop-file-utils \
		x11/gtk+4,-guic

CONFIGURE_STYLE =	cargo

# writes completions and the man page into the source tree
MODCARGO_FEATURES =	ci-release

NO_TEST =	Yes

post-install:
	${INSTALL_DATA_DIR} ${PREFIX}/share/applications \
		${PREFIX}/share/icons/hicolor/scalable/apps \
		${PREFIX}/share/zsh/site-functions
	${INSTALL_DATA} ${WRKSRC}/satty.desktop ${PREFIX}/share/applications/
	${INSTALL_DATA} ${WRKSRC}/assets/satty.svg \
		${PREFIX}/share/icons/hicolor/scalable/apps/
	${INSTALL_DATA} ${WRKSRC}/completions/_satty ${PREFIX}/share/zsh/site-functions/
	${INSTALL_MAN} ${WRKSRC}/man/satty.1 ${PREFIX}/man/man1/

.include "crates.inc"

.include <bsd.port.mk>
