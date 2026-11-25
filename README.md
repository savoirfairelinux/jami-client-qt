# Jami

![jami-logo](https://jami.net/assets/images/logo-jami.svg?v=8595727d35)

#### Share, freely and privately

# Introduction

Jami provides all its users a universal communication tool, autonomous, free, secure and built on a distributed architecture thus requiring no authority or central server to function.

`jami` is the cross platform client for [Jami](https://jami.net/).

For more information about the jami project, see the following:

- Main website: https://jami.net/
- Download: https://jami.net/download/
- Bug tracker: https://git.jami.net/
- Repositories: https://review.jami.net

## Circles

Circles appear in the icon rail beside conversations, with Settings above account
selection at the bottom. Select a circle to show its channels in the floating conversation
list panel, or the Jami icon to return to conversations. The plus button below
the circle list creates a circle with a `general` channel; invitations appear
in the rail.

The workspace provides channel search, per-channel drafts, member invitations
and moderation, permissions, and channel archival. Channels are shown as
conversations: they use the same conversation view, composer and messages as
other chats, with replies, reactions, edits and optional threaded view. They
support single-pane back navigation in narrow windows. Circle names,
descriptions and avatars, and channel names and topics are shared profiles.
Use the circle's information button for its profile, members, channels and
permissions. The conversation details button opens a channel's topic, status
and permissions; right-click a channel to edit its profile or archive it.
Archived channels are hidden from the channel list.
Permissions and membership remain enforced by the daemon. An administrator
leaving without a successor ends the circle for all members.

When creating a channel, inherit the circle's permissions, choose **Group** for
member posting, choose **Feed** for administrator posts with member comments
and reactions, or choose **Custom** to set the default member permissions.
Channels use the feed layout when their default member permissions allow
reading but not starting new posts. This applies to inherited and custom
rules as well as the Feed preset, and is the same for administrators and
other members. Circle channels do not support attachments.

# Getting involved

- Browse our [current issues](https://git.jami.net/savoirfairelinux/jami-client-qt/issues), or file an issue.
- IRC: #jami on libera.chat
- ML: jami@gnu.org
- Documentation: https://docs.jami.net
- Localization happens on [Transifex](https://www.transifex.com/savoirfairelinux/jami/dashboard/)
- [Our contributions propositions](https://git.jami.net/groups/savoirfairelinux/-/epics/1) or [feature requests](https://docs.jami.net/developer/feature-requests.html) asked by the community
- Packaging: Feel free to contact us

## Notes

- Coding style is managed by the clang-format and qmlformat, if you want to contribute, please use the pre-commit hook automatically installed with `./build.py --init --qt=<path/to/qt>`
- We use gerrit for our review. Please read about [working with Gerrit](https://docs.jami.net/developer/working-with-gerrit.html) if you want to submit patches.

## Build

cf [INSTALL.md](/INSTALL.md)

# License

Copyright (C) 2020-2026 Savoir-faire Linux Inc.

Jami is free software; you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation; either version 3 of the License, or (at your option) any later version.

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

You should have received a copy of the GNU General Public License along with this program.  If not, see <http://www.gnu.org/licenses/>.
