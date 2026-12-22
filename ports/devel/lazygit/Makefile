COMMENT =		simple terminal UI for git

MODGO_MODNAME =		github.com/jesseduffield/lazygit
MODGO_VERSION =		v0.68.0

DISTNAME =		lazygit-${MODGO_VERSION}
WRKDIST =		${WRKDIR}/${MODGO_MODNAME}@${MODGO_VERSION}

CATEGORIES =		devel

HOMEPAGE =		https://github.com/jesseduffield/lazygit

# MIT
PERMIT_PACKAGE =	Yes

WANTLIB += c pthread

MODULES =		lang/go
MODGO_LDFLAGS +=	-X main.version=${MODGO_VERSION:S/v//}

.include "modules.inc"
.include <bsd.port.mk>
