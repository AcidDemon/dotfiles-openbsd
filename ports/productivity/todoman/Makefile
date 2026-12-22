COMMENT =	command line todo manager for iCalendar files

MODPY_DISTV =	4.7.0
DISTNAME =	todoman-${MODPY_DISTV}
PKGNAME =	${DISTNAME}

CATEGORIES =	productivity

HOMEPAGE =	https://github.com/pimutils/todoman

# ISC
PERMIT_PACKAGE =	Yes

MODULES =	lang/python
MODPY_PI =	Yes
MODPY_PYBUILD =	setuptools_scm

RUN_DEPENDS =	devel/py-click${MODPY_FLAVOR} \
		devel/py-click-log${MODPY_FLAVOR} \
		devel/py-dateutil${MODPY_FLAVOR} \
		textproc/py-humanize${MODPY_FLAVOR} \
		devel/py-parsedatetime${MODPY_FLAVOR} \
		devel/py-xdg${MODPY_FLAVOR} \
		devel/py-urwid${MODPY_FLAVOR} \
		devel/py-icalendar${MODPY_FLAVOR}

NO_TEST =	Yes

.include <bsd.port.mk>
