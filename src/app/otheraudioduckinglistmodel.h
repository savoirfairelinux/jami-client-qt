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

#pragma once

#include <QAbstractListModel>
#include <QtTranslation>

// Choices for how much macOS lowers other apps' audio during calls.
class OtherAudioDuckingListModel : public QAbstractListModel
{
    Q_OBJECT
public:
    enum Role { OtherAudioDuckingOption = Qt::UserRole + 1, OtherAudioDuckingValue };
    Q_ENUM(Role);

    explicit OtherAudioDuckingListModel(QObject* parent = nullptr);

    int rowCount(const QModelIndex& parent = QModelIndex()) const override;
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    // Row of the stored daemon value; unknown values select the default (row 0).
    Q_INVOKABLE int getCurrentSettingIndex(const QString& currentSelection) const;

private:
    // Display labels, translated at lookup time in data().
    QList<const char*> options_ = {QT_TRANSLATE_NOOP("OtherAudioDuckingListModel", "Normal (default)"),
                                   QT_TRANSLATE_NOOP("OtherAudioDuckingListModel", "Light")};
    // Stable values stored by the daemon, parallel to options_. Never
    // translated or displayed. The first one is the daemon default.
    QList<QString> values_ = {QStringLiteral("normal"), QStringLiteral("light")};
};
