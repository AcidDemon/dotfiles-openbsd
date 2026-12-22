COMMENT =		smart tmux session manager

MODGO_MODNAME =		github.com/joshmedeski/sesh/v2
MODGO_VERSION =		v2.38.0

DISTNAME =		sesh-${MODGO_VERSION}
WRKDIST =		${WRKDIR}/${MODGO_MODNAME}@${MODGO_VERSION}

CATEGORIES =		sysutils

HOMEPAGE =		https://github.com/joshmedeski/sesh

# MIT
PERMIT_PACKAGE =	Yes

WANTLIB += c pthread

MODULES =		lang/go
MODGO_LDFLAGS +=	-X main.version=${MODGO_VERSION}

.include "modules.inc"
.include <bsd.port.mk>
