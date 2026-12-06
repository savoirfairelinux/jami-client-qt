/*
 * Copyright (C) 2021-2026 Savoir-faire Linux Inc.
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

#pragma once

#include "selectablelistproxymodel.h"

#include <api/conversationmodel.h>

#include <QSortFilterProxyModel>

using namespace lrc::api;

// The top level filtered and sorted model to be consumed by QML ListViews
class ConversationListProxyModel final : public SelectableListProxyModel
{
    Q_OBJECT

public:
    enum Category { All, OneToOne, Groups, Feeds, Lists };
    Q_ENUM(Category)

    explicit ConversationListProxyModel(QAbstractListModel* model, QObject* parent = nullptr);
    bool filterAcceptsRow(int sourceRow, const QModelIndex& sourceParent) const override;
    bool lessThan(const QModelIndex& left, const QModelIndex& right) const override;

    static Category categoryForMode(conversation::Mode mode);
    Q_INVOKABLE void setFilter(const QString& filterString);
    void setCategory(Category category);
    void setContactList(const QString& name);
    void setInvitationsOnly(bool invitationsOnly);
    Q_INVOKABLE void ignoreFiltering(const QStringList& highlighted)
    {
        ignored_ = highlighted;
    }

private:
    Category category_ {All};
    QString contactList_;
    bool invitationsOnly_ {false};
    QStringList ignored_ {};
};
