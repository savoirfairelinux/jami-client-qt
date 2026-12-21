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

#include "app/otheraudioduckinglistmodel.h"

#include <gtest/gtest.h>

using Role = OtherAudioDuckingListModel::Role;

// The values are what the daemon stores; they must stay stable and in the
// order the settings combo box shows them, with today's behavior first.
TEST(OtherAudioDuckingListModel, OffersTheDaemonValuesWithTheDefaultFirst)
{
    OtherAudioDuckingListModel model;
    ASSERT_EQ(model.rowCount(), 2);
    EXPECT_EQ(model.data(model.index(0, 0), Role::OtherAudioDuckingValue).toString(), "normal");
    EXPECT_EQ(model.data(model.index(1, 0), Role::OtherAudioDuckingValue).toString(), "light");
}

TEST(OtherAudioDuckingListModel, EveryChoiceHasALabel)
{
    OtherAudioDuckingListModel model;
    for (int row = 0; row < model.rowCount(); ++row)
        EXPECT_FALSE(model.data(model.index(row, 0), Role::OtherAudioDuckingOption).toString().isEmpty());
}

TEST(OtherAudioDuckingListModel, SelectsTheStoredValue)
{
    OtherAudioDuckingListModel model;
    EXPECT_EQ(model.getCurrentSettingIndex("normal"), 0);
    EXPECT_EQ(model.getCurrentSettingIndex("light"), 1);
}

TEST(OtherAudioDuckingListModel, AnUnknownValueSelectsTheDefault)
{
    OtherAudioDuckingListModel model;
    EXPECT_EQ(model.getCurrentSettingIndex("bogus"), 0);
    EXPECT_EQ(model.getCurrentSettingIndex(""), 0);
}
