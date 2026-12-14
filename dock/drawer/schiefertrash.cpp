/*
 * Schiefer: state of the trash for the trash drawer
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include "schiefertrash.h"

#include <KCoreDirLister>
#include <KIO/EmptyTrashJob>
#include <KIO/JobUiDelegate>
#include <KIO/JobUiDelegateFactory>

#include <QUrl>

using namespace Qt::StringLiterals;

SchieferTrash::SchieferTrash(QObject *parent)
    : QObject(parent)
{
}

bool SchieferTrash::active() const
{
    return m_lister != nullptr;
}

void SchieferTrash::setActive(bool active)
{
    if (active == this->active())
        return;
    if (active) {
        // the trash worker reports changes through KDirNotify, the lister follows them
        m_lister = new KCoreDirLister(this);
        m_lister->setAutoErrorHandlingEnabled(false);
        connect(m_lister, &KCoreDirLister::itemsAdded, this, &SchieferTrash::updateCount);
        connect(m_lister, &KCoreDirLister::itemsDeleted, this, &SchieferTrash::updateCount);
        connect(m_lister, &KCoreDirLister::clear, this, &SchieferTrash::updateCount);
        connect(m_lister, &KCoreDirLister::completed, this, &SchieferTrash::updateCount);
        m_lister->openUrl(QUrl(u"trash:/"_s));
    } else {
        delete m_lister;
        m_lister = nullptr;
        updateCount();
    }
    Q_EMIT activeChanged();
}

int SchieferTrash::count() const
{
    return m_count;
}

void SchieferTrash::updateCount()
{
    const int count = m_lister ? m_lister->items().count() : 0;
    if (count != m_count) {
        m_count = count;
        Q_EMIT countChanged();
    }
}

void SchieferTrash::emptyTrash()
{
    // without a widget delegate there is no confirmation, and then nothing is emptied
    KJobUiDelegate *created = KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr);
    auto *delegate = qobject_cast<KIO::JobUiDelegate *>(created);
    if (!delegate || !delegate->askDeleteConfirmation({}, KIO::JobUiDelegate::EmptyTrash, KIO::JobUiDelegate::DefaultConfirmation)) {
        delete created;
        return;
    }
    KIO::Job *job = KIO::emptyTrash();
    job->setUiDelegate(delegate);
}
