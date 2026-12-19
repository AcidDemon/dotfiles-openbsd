/*
 * BSD Auth backend for OpenBSD, which has no PAM
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 */

#include "BsdAuthBackend.h"
#include "HelperApp.h"
#include "UserSession.h"
#include "AuthMessages.h"

#include <QtCore/QProcessEnvironment>

#include <sys/types.h>
#include <sys/stat.h>
#include <errno.h>
#include <fcntl.h>
#include <login_cap.h>
#include <bsd_auth.h>
#include <pwd.h>
#include <string.h>
#include <unistd.h>

namespace SDDM {
    // the parent is created by root at boot; a per-user directory below it can't be squatted the way /tmp can
    static const char runtimeParent[] = "/var/run/xdg";

    // no logind or pam_xdg to make XDG_RUNTIME_DIR, and the greeter's compositor won't start without one
    static QString runtimeDir(const struct passwd *pw) {
        if (mkdir(runtimeParent, 0755) != 0 && errno != EEXIST)
            return QString();
        struct stat st;
        if (lstat(runtimeParent, &st) != 0 || !S_ISDIR(st.st_mode) || st.st_uid != 0 || (st.st_mode & 022))
            return QString();

        const QByteArray dir = QByteArray(runtimeParent) + '/' + pw->pw_name;
        if (mkdir(dir.constData(), 0700) != 0 && errno != EEXIST)
            return QString();
        int fd = open(dir.constData(), O_RDONLY | O_DIRECTORY | O_NOFOLLOW);
        if (fd < 0)
            return QString();
        bool ok = fstat(fd, &st) == 0 && S_ISDIR(st.st_mode)
                && fchown(fd, pw->pw_uid, pw->pw_gid) == 0 && fchmod(fd, 0700) == 0;
        close(fd);
        return ok ? QString::fromLocal8Bit(dir) : QString();
    }

    BsdAuthBackend::BsdAuthBackend(HelperApp *parent)
            : Backend(parent) {
    }

    bool BsdAuthBackend::start(const QString &user) {
        m_user = user;
        return true;
    }

    bool BsdAuthBackend::authenticate() {
        // what the sddm-greeter and sddm-autologin PAM services do with pam_permit
        if (m_greeter || m_autologin) {
            if (m_user.isEmpty() || !getpwnam(qPrintable(m_user))) {
                m_app->error(QStringLiteral("Unknown user"), Auth::ERROR_AUTHENTICATION);
                return false;
            }
            return true;
        }

        Request request { {
            { AuthPrompt::LOGIN_USER, QStringLiteral("login:"), false },
            { AuthPrompt::LOGIN_PASSWORD, QStringLiteral("Password: "), true }
        } };
        Request response = m_app->request(request);

        QByteArray user = m_user.toLocal8Bit();
        QByteArray password;
        for (Prompt &p : response.prompts) {
            if (p.type == AuthPrompt::LOGIN_USER && user.isEmpty())
                user = p.response;
            else if (p.type == AuthPrompt::LOGIN_PASSWORD)
                password = p.response;
        }
        response.clear();

        if (user.isEmpty()) {
            m_app->error(QStringLiteral("No user name"), Auth::ERROR_AUTHENTICATION);
            return false;
        }

        // auth_userokay() also runs the approval script and checks the login class, as login(1) does
        password.detach();
        const bool ok = auth_userokay(user.data(), nullptr, const_cast<char *>("auth-sddm"), password.data()) != 0;
        explicit_bzero(password.data(), password.size());

        if (!ok) {
            // the delay pam_unix would add, so the greeter can't be used to guess quickly
            sleep(2);
            m_app->error(QStringLiteral("Authentication failure"), Auth::ERROR_AUTHENTICATION);
            return false;
        }

        m_user = QString::fromLocal8Bit(user);
        return true;
    }

    bool BsdAuthBackend::openSession() {
        struct passwd *pw = getpwnam(qPrintable(m_user));
        if (!pw) {
            m_app->error(QStringLiteral("Unknown user"), Auth::ERROR_INTERNAL);
            return false;
        }

        QProcessEnvironment env = m_app->session()->processEnvironment();
        if (!env.contains(QStringLiteral("XDG_RUNTIME_DIR"))) {
            const QString dir = runtimeDir(pw);
            if (dir.isEmpty()) {
                m_app->error(QStringLiteral("Could not create XDG_RUNTIME_DIR"), Auth::ERROR_INTERNAL);
                return false;
            }
            env.insert(QStringLiteral("XDG_RUNTIME_DIR"), dir);
            m_app->session()->setProcessEnvironment(env);
        }
        return Backend::openSession();
    }

    QString BsdAuthBackend::userName() {
        return m_user;
    }
}
