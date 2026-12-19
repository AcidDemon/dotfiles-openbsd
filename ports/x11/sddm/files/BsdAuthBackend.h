/*
 * BSD Auth backend for OpenBSD, which has no PAM
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 */

#ifndef BSDAUTHBACKEND_H
#define BSDAUTHBACKEND_H

#include "../Backend.h"

namespace SDDM {
    class BsdAuthBackend : public Backend
    {
        Q_OBJECT
    public:
        explicit BsdAuthBackend(HelperApp *parent);

    public slots:
        bool start(const QString &user = QString()) override;
        bool authenticate() override;
        bool openSession() override;

        QString userName() override;

    private:
        QString m_user;
    };
}

#endif // BSDAUTHBACKEND_H
