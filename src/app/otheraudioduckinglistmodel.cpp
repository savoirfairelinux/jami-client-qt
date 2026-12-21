/*
 * Copyright (C) 2026 Savoir-faire Linux Inc.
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
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#include "otheraudioduckinglistmodel.h"

#include <QCoreApplication>

OtherAudioDuckingListModel::OtherAudioDuckingListModel(QObject* parent)
    : QAbstractListModel(parent)
{}

int
OtherAudioDuckingListModel::rowCount(const QModelIndex& parent) const
{
    return parent.isValid() ? 0 : options_.size();
}

QVariant
OtherAudioDuckingListModel::data(const QModelIndex& index, int role) const
{
    if (!index.isValid() || index.row() >= options_.size())
        return {};

    switch (role) {
    case Role::OtherAudioDuckingOption:
        return QCoreApplication::translate("OtherAudioDuckingListModel", options_.at(index.row()));
    case Role::OtherAudioDuckingValue:
        return values_.at(index.row());
    }
    return {};
}

QHash<int, QByteArray>
OtherAudioDuckingListModel::roleNames() const
{
    return {{Role::OtherAudioDuckingOption, "OtherAudioDuckingOption"},
            {Role::OtherAudioDuckingValue, "OtherAudioDuckingValue"}};
}

int
OtherAudioDuckingListModel::getCurrentSettingIndex(const QString& currentSelection) const
{
    const auto index = values_.indexOf(currentSelection);
    return index < 0 ? 0 : index;
}
