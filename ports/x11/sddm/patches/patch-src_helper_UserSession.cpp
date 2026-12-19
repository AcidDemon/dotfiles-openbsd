--- src/helper/UserSession.cpp
+++ src/helper/UserSession.cpp
@@ -39,9 +39,12 @@
 #include <unistd.h>
 #include <fcntl.h>
 #include <sched.h>
-#ifdef Q_OS_FREEBSD
+#if defined(Q_OS_FREEBSD) || defined(Q_OS_OPENBSD)
 #include <login_cap.h>
 #endif
+#ifdef Q_OS_OPENBSD
+#include <util.h>
+#endif
 
 namespace SDDM {
     UserSession::UserSession(HelperApp *parent)
@@ -276,7 +279,12 @@ namespace SDDM {
             exit(Auth::HELPER_OTHER_ERROR);
         }
 
-#if defined(Q_OS_FREEBSD)
+#if defined(Q_OS_OPENBSD)
+        // as login(1) does on the console: fbtab(5) hands /dev/dri, wskbd and wsmouse to
+        // whoever owns the seat, the greeter's user included
+        login_fbtab("ttyC0", pw.pw_uid, pw.pw_gid);
+#endif
+#if defined(Q_OS_FREEBSD) || defined(Q_OS_OPENBSD)
         // execve() uses the environment prepared in Backend::openSession(),
         // therefore environment variables which are set here are ignored.
         if (setusercontext(NULL, &pw, pw.pw_uid, LOGIN_SETALL) != 0) {
@@ -342,7 +350,7 @@ namespace SDDM {
             qCritical() << "setuid(" << pw.pw_uid << ") failed for user: " << username;
             exit(Auth::HELPER_OTHER_ERROR);
         }
-#endif /* Q_OS_FREEBSD */
+#endif /* Q_OS_FREEBSD || Q_OS_OPENBSD */
         if (chdir(pw.pw_dir) != 0) {
             qCritical() << "chdir(" << pw.pw_dir << ") failed for user: " << username;
             qCritical() << "verify directory exist and has sufficient permissions";
