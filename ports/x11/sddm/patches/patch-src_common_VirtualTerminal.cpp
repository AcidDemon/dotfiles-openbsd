--- src/common/VirtualTerminal.cpp
+++ src/common/VirtualTerminal.cpp
@@ -29,6 +29,8 @@
 #include <signal.h>
 #ifdef __FreeBSD__
 #include <sys/consio.h>
+#elif defined(__OpenBSD__)
+#include <dev/wscons/wsdisplay_usl_io.h>
 #else
 #include <linux/vt.h>
 #include <linux/kd.h>
@@ -37,8 +39,14 @@
 #include <qscopeguard.h>
 #include <QFileInfo>
 
+#ifdef __OpenBSD__
+// no real-time signals; Xorg's wscons code uses the same pair
+#define RELEASE_DISPLAY_SIGNAL (SIGUSR1)
+#define ACQUIRE_DISPLAY_SIGNAL (SIGUSR2)
+#else
 #define RELEASE_DISPLAY_SIGNAL (SIGRTMAX)
 #define ACQUIRE_DISPLAY_SIGNAL (SIGRTMAX - 1)
+#endif
 
 namespace SDDM {
     namespace VirtualTerminal {
@@ -50,6 +58,22 @@ namespace SDDM {
             return QStringLiteral("/dev/ttyv%1").arg(c);
         }
 
+        int getVtActive(int fd) {
+            int vtActive = 0;
+            if (ioctl(fd, VT_GETACTIVE, &vtActive) < 0) {
+                qCritical() << "Failed to get current VT:" << strerror(errno);
+                return -1;
+            }
+            return vtActive;
+        }
+#elif defined(__OpenBSD__)
+        // wscons screens: VT 1 is ttyC0, VT 11 is ttyCa
+        const char *defaultVtPath = "/dev/ttyC0";
+
+        QString path(int vt) {
+            return QStringLiteral("/dev/ttyC%1").arg(vt - 1, 0, 16);
+        }
+
         int getVtActive(int fd) {
             int vtActive = 0;
             if (ioctl(fd, VT_GETACTIVE, &vtActive) < 0) {
@@ -120,6 +144,11 @@ namespace SDDM {
             if (getmodeReply.mode != VT_AUTO)
                 goto out;
 
+#ifndef KDGETMODE
+            // wscons can't report the display mode, so leave a VT_AUTO screen to the kernel
+            goto out;
+#else
+
             if (ioctl(fd, KDGETMODE, &kernelDisplayMode) < 0) {
                 qWarning() << "Failed to query kernel display mode:" << strerror(errno);
                 ok = false;
@@ -127,6 +156,7 @@ namespace SDDM {
 
             if (kernelDisplayMode == KD_TEXT)
                 goto out;
+#endif
 
             // VT is in the VT_AUTO + KD_GRAPHICS state, fix it
             if (vt_auto) {
