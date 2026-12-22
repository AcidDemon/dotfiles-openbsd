COMMENT =		render markdown on the command line

MODGO_MODNAME =		charm.land/glow/v3
MODGO_VERSION =		v3.0.0

DISTNAME =		glow-${MODGO_VERSION}
WRKDIST =		${WRKDIR}/${MODGO_MODNAME}@${MODGO_VERSION}

CATEGORIES =		textproc

HOMEPAGE =		https://github.com/charmbracelet/glow

# MIT
PERMIT_PACKAGE =	Yes

WANTLIB += c pthread

MODULES =		lang/go
MODGO_LDFLAGS +=	-X main.Version=${MODGO_VERSION:S/v//}

.include "modules.inc"
.include <bsd.port.mk>
