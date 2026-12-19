--- src/helper/Backend.cpp
+++ src/helper/Backend.cpp
@@ -21,7 +21,11 @@
 #include "Backend.h"
 #include "HelperApp.h"
 
+#if defined(Q_OS_OPENBSD)
+#include "backend/BsdAuthBackend.h"
+#else
 #include "backend/PamBackend.h"
+#endif
 #include "Configuration.h"
 #include "UserSession.h"
 
@@ -42,7 +46,11 @@ namespace SDDM {
 
     Backend *Backend::get(HelperApp* parent)
     {
+#if defined(Q_OS_OPENBSD)
+        return new BsdAuthBackend(parent);
+#else
         return new PamBackend(parent);
+#endif
     }
 
     void Backend::setAutologin(bool on) {
