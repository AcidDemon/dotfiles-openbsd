--- src/helper/HelperApp.cpp
+++ src/helper/HelperApp.cpp
@@ -41,7 +41,14 @@
 #if defined(Q_OS_LINUX)
 #include <utmp.h>
 #endif
+#if defined(Q_OS_OPENBSD)
+#include <utmp.h>
+#include <util.h>
+#include <time.h>
+#include "VirtualTerminal.h"
+#else
 #include <utmpx.h>
+#endif
 #include <QByteArray>
 #include <signal.h>
 
@@ -301,6 +308,18 @@ namespace SDDM {
     }
 
     void HelperApp::utmpLogin(const QString &vt, const QString &displayName, const QString &user, qint64 pid, bool authSuccessful) {
+#if defined(Q_OS_OPENBSD)
+        // no utmpx: login(3) writes utmp and wtmp; there is no btmp for failed logins
+        Q_UNUSED(pid);
+        if (!authSuccessful || vt.isEmpty())
+            return;
+        struct utmp entry { };
+        strncpy(entry.ut_line, qPrintable(VirtualTerminal::path(vt.toInt()).mid(5)), sizeof(entry.ut_line));
+        strncpy(entry.ut_name, qPrintable(user), sizeof(entry.ut_name));
+        strncpy(entry.ut_host, qPrintable(displayName), sizeof(entry.ut_host));
+        entry.ut_time = time(nullptr);
+        login(&entry);
+#else
         struct utmpx entry { };
         struct timeval tv;
 
@@ -339,9 +358,19 @@ namespace SDDM {
 #if defined(Q_OS_LINUX)
         updwtmpx(authSuccessful ? "/var/log/wtmp" : "/var/log/btmp", &entry);
 #endif
+#endif /* Q_OS_OPENBSD */
     }
 
     void HelperApp::utmpLogout(const QString &vt, const QString &displayName, qint64 pid) {
+#if defined(Q_OS_OPENBSD)
+        Q_UNUSED(displayName);
+        Q_UNUSED(pid);
+        if (vt.isEmpty())
+            return;
+        const QByteArray line = VirtualTerminal::path(vt.toInt()).mid(5).toLocal8Bit();
+        if (logout(line.constData()))
+            logwtmp(line.constData(), "", "");
+#else
         struct utmpx entry { };
         struct timeval tv;
 
@@ -378,6 +407,7 @@ namespace SDDM {
 #elif defined(Q_OS_FREEBSD)
         pututxline(&entry);
 #endif
+#endif /* Q_OS_OPENBSD */
     }
 }
 
