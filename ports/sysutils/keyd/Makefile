COMMENT =	key remapping daemon

DIST_TUPLE =	github rvaiya keyd v2.6.0 .
PKGNAME =	keyd-2.6.0
REVISION =	0
CATEGORIES =	sysutils

HOMEPAGE =	https://github.com/rvaiya/keyd

# MIT
PERMIT_PACKAGE =	Yes

WANTLIB +=	c pthread

NO_TEST =	Yes

# needs the vkbd(4) kernel patch
ONLY_FOR_ARCHS =	amd64

KEYD_SRCS =	config.c daemon.c evloop.c ini.c ipc.c keyboard.c keyd.c \
		keys.c log.c macro.c monitor.c string.c unicode.c util.c \
		check.c device-wscons.c vkbd/wscons.c

post-extract:
	cp ${FILESDIR}/wscons-common.h ${FILESDIR}/device-wscons.c ${WRKSRC}/src/
	cp ${FILESDIR}/vkbd-wscons.c ${WRKSRC}/src/vkbd/wscons.c

do-build:
	cd ${WRKSRC}/src && ${CC} ${CFLAGS} -std=c11 -D_DEFAULT_SOURCE \
	    -DVERSION=\"v2.6.0\" \
	    -DSOCKET_PATH=\"/var/run/keyd.socket\" \
	    -DCONFIG_DIR=\"${SYSCONFDIR}/keyd\" \
	    -DDATA_DIR=\"${TRUEPREFIX}/share/keyd\" \
	    ${KEYD_SRCS} -lpthread -o keyd

do-install:
	${INSTALL_PROGRAM} ${WRKSRC}/src/keyd ${PREFIX}/bin/keyd
	gunzip -c ${WRKSRC}/data/keyd.1.gz > ${PREFIX}/man/man1/keyd.1
	${INSTALL_DATA_DIR} ${PREFIX}/share/keyd/layouts \
	    ${PREFIX}/share/examples/keyd
	${INSTALL_DATA} ${WRKSRC}/layouts/* ${PREFIX}/share/keyd/layouts/
	${INSTALL_DATA} ${WRKSRC}/data/keyd.compose ${PREFIX}/share/keyd/
	${INSTALL_DATA} ${WRKSRC}/examples/* ${PREFIX}/share/examples/keyd/

.include <bsd.port.mk>
