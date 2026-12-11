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

import QtQuick

import net.jami.Constants 1.1
import "../../commoncomponents"

// Compact, read-only chips for a contact's lists. Shows as many chips as fit
// in the given width and summarizes the rest in a "+N" chip.
Item {
    id: root

    property var lists: []
    property real spacing: 4

    readonly property real overflowWidth: overflowMeasure.implicitWidth
    readonly property real fullWidth: {
        let total = 0;
        for (let i = 0; i < repeater.count; i++)
            total += chipWidth(i) + (i > 0 ? spacing : 0);
        return total;
    }

    readonly property var visibleIndexes: {
        const indexes = [];
        const fitsAll = fullWidth <= width;
        // Reserve room for the widest possible overflow chip to avoid a binding loop on its text.
        let remaining = width - overflowWidth;
        for (let i = 0; i < repeater.count; i++) {
            const cost = chipWidth(i) + spacing;
            if (fitsAll || cost <= remaining) {
                indexes.push(i);
                remaining -= cost;
            }
        }
        return indexes;
    }
    readonly property var hiddenLists: lists.filter((list, index) => !visibleIndexes.includes(index))
    readonly property int hiddenCount: hiddenLists.length

    function chipWidth(i) {
        const chip = repeater.itemAt(i);
        return chip ? chip.width : 0;
    }

    implicitWidth: fullWidth
    implicitHeight: overflowMeasure.implicitHeight
    clip: true

    component ListChip: JamiChip {
        chipSize: JamiChip.Size.Dense
        variant: JamiChip.Variant.NeutralOutlined
        leftPadding: 8
        rightPadding: 8
        outlineColor: JamiTheme.smartListChipBorderColor
        activeFocusOnTab: false
        toolTipText: text
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.spacing

        Repeater {
            id: repeater

            model: root.lists

            delegate: ListChip {
                text: modelData
                width: Math.min(implicitWidth, JamiTheme.smartListListChipMaxWidth)
                visible: root.visibleIndexes.includes(index)
            }
        }

        ListChip {
            objectName: "contactListOverflowChip"
            visible: root.hiddenCount > 0 && root.width >= implicitWidth
            text: "+" + root.hiddenCount
            toolTipText: root.hiddenLists.join(", ")
            Accessible.description: toolTipText
        }
    }

    ListChip {
        id: overflowMeasure

        visible: false
        text: "+" + root.lists.length
    }
}
