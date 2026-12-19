/*
 * Checks the calling user's password with BSD Auth for the Quickshell
 * lock screen, since OpenBSD has no PAM. Installed setgid auth, like
 * swaylock and xlock. Reads the password from stdin, up to a newline;
 * exits 0 when it is correct and 1 when it is not.
 */

#include <sys/types.h>

#include <bsd_auth.h>
#include <login_cap.h>
#include <pwd.h>
#include <string.h>
#include <unistd.h>

int
main(void)
{
	char buf[1024];
	struct passwd *pw;
	ssize_t n;
	size_t len = 0;
	int ok;

	if (pledge("stdio rpath getpw proc exec", NULL) == -1)
		return 2;
	if ((pw = getpwuid(getuid())) == NULL)
		return 2;

	while (len < sizeof(buf) - 1 &&
	    (n = read(STDIN_FILENO, buf + len, sizeof(buf) - 1 - len)) > 0) {
		len += n;
		if (memchr(buf + len - n, '\n', n) != NULL)
			break;
	}
	buf[len] = '\0';
	buf[strcspn(buf, "\n")] = '\0';

	ok = auth_userokay(pw->pw_name, NULL, "auth-quickshell", buf);
	explicit_bzero(buf, sizeof(buf));
	if (!ok) {
		sleep(2);
		return 1;
	}
	return 0;
}
