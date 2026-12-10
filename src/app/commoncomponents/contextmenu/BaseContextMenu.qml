/*
 * Copyright (C) 2020-2026 Savoir-faire Linux Inc.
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
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import net.jami.Constants 1.1

Menu {
    id: root

    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside | Popup.CloseOnPressOutsideParent

    property int menuItemsPreferredHeight: 0
    property int menuSeparatorPreferredHeight: 0

    implicitWidth: {
        let widestRow = 0;
        for (let i = 0; i < root.count; ++i) {
            const item = root.itemAt(i);
            // Closed popups hide every row, but still need a width before opening.
            if (item && (!root.visible || item.visible))
                widestRow = Math.max(widestRow, item.implicitWidth);
        }

        const preferred = Math.ceil(widestRow + leftPadding + rightPadding);
        const window = root.parent ? root.parent.Window.window : null;
        if (!window)
            return preferred;
        const available = window.width - Math.max(0, leftMargin) - Math.max(0, rightMargin);
        return Math.max(0, Math.min(preferred, available));
    }

    topPadding: JamiTheme.menuBorderPreferredHeight
    bottomPadding: JamiTheme.menuBorderPreferredHeight

    property bool alignItemIcons: false

    Component {
        id: separatorComponent

        GeneralMenuSeparator {}
    }

    function loadMenuItems(menuItems) {
        var visibleItems = menuItems.filter(item => item.canTrigger);
        alignItemIcons = visibleItems.some(item => item instanceof GeneralMenuItem && item.iconSource.length > 0);

        // Add the items to the menu
        for (var i = 0; i < visibleItems.length; ++i) {
            const item = visibleItems[i];
            if (i > 0 && (visibleItems[i - 1].addMenuSeparatorAfter || item.addMenuSeparatorBefore))
                root.addItem(separatorComponent.createObject());
            item.parentMenu = root;
            root.addItem(item);
            if (menuItemsPreferredHeight)
                item.itemPreferredHeight = menuItemsPreferredHeight;
        }
    }

    font.pointSize: JamiTheme.menuFontSize

    background: Rectangle {
        color: JamiTheme.globalIslandColor
        radius: JamiTheme.baseContextMenuRadius
        layer.enabled: true
        layer.effect: DropShadow {
            z: -1
            horizontalOffset: 3.0
            verticalOffset: 3.0
            radius: 7
            color: "#29000000"
            transparentBorder: true
            samples: radius + 1
        }
    }

    Component.onDestruction: {
        if (typeof menuItemsToLoad !== "undefined" && menuItemsToLoad)
            menuItemsToLoad.forEach(item => item.parent = null)
    }
}
