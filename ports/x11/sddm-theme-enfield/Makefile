COMMENT =	enfield SDDM theme from qylock

COMMIT =	519310704a917733d6afeb597f27b3845518da51
DIST_TUPLE =	github Darkkal44 qylock ${COMMIT} .
# same commit as nixfiles pkgs/sddm-enfield
PKGNAME =	sddm-theme-enfield-0.20260805

CATEGORIES =	x11

HOMEPAGE =	https://github.com/Darkkal44/qylock

# GPLv3
PERMIT_PACKAGE =	Yes

RUN_DEPENDS =	x11/qt6/qt5compat \
		x11/qt6/qtmultimedia \
		x11/sddm

NO_BUILD =	Yes
NO_TEST =	Yes

do-install:
	${INSTALL_DATA_DIR} ${PREFIX}/share/sddm/themes
	cp -R ${WRKSRC}/themes/enfield ${PREFIX}/share/sddm/themes/

.include <bsd.port.mk>
