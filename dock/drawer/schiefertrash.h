/*
 * Schiefer: state of the trash for the trash drawer (number of items, empty or full)
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#pragma once

#include <QObject>
#include <qqmlregistration.h>

class KCoreDirLister;

class SchieferTrash : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(TrashState)

    // off: no listing of trash:/ (drawers with other faces)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    explicit SchieferTrash(QObject *parent = nullptr);

    bool active() const;
    void setActive(bool active);
    int count() const;

    // asks as Dolphin does, then empties the trash
    Q_INVOKABLE void emptyTrash();

Q_SIGNALS:
    void activeChanged();
    void countChanged();

private:
    void updateCount();

    KCoreDirLister *m_lister = nullptr;
    int m_count = 0;
};
