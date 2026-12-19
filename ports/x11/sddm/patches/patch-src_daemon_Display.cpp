--- src/daemon/Display.cpp
+++ src/daemon/Display.cpp
@@ -560,7 +560,13 @@ namespace SDDM {
     void Display::slotSessionStarted(bool success) {
         qDebug() << "Session started" << success;
         if (success) {
+#ifdef Q_OS_OPENBSD
+            // no logind takes the display from the greeter's compositor on the
+            // VT switch, and the session's compositor cannot start until it is gone
+            m_greeter->stop();
+#else
             QTimer::singleShot(5000, m_greeter, &Greeter::stop);
+#endif
         }
     }
 }
