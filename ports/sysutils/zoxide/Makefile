COMMENT =	smarter cd command that learns your habits

DIST_TUPLE =	github ajeetdsouza zoxide v0.11.0 .

CATEGORIES =	sysutils

# MIT
PERMIT_PACKAGE =	Yes

WANTLIB +=	${MODCARGO_WANTLIB}

MODULES =	devel/cargo

CONFIGURE_STYLE =	cargo

post-install:
	${INSTALL_MAN} ${WRKSRC}/man/man1/*.1 ${PREFIX}/man/man1/
	${INSTALL_DATA_DIR} ${PREFIX}/share/zsh/site-functions
	${INSTALL_DATA} ${WRKSRC}/contrib/completions/_zoxide \
		${PREFIX}/share/zsh/site-functions/

.include "crates.inc"

.include <bsd.port.mk>
