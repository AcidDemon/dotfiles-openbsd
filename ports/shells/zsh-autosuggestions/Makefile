COMMENT =	fish-like autosuggestions for zsh

DIST_TUPLE =	github zsh-users zsh-autosuggestions v0.7.1 .

CATEGORIES =	shells

# MIT
PERMIT_PACKAGE =	Yes

RUN_DEPENDS =	shells/zsh

NO_BUILD =	Yes
NO_TEST =	Yes

do-install:
	${INSTALL_DATA_DIR} ${PREFIX}/share/zsh-autosuggestions
	${INSTALL_DATA} ${WRKSRC}/zsh-autosuggestions.zsh \
		${PREFIX}/share/zsh-autosuggestions/

.include <bsd.port.mk>
