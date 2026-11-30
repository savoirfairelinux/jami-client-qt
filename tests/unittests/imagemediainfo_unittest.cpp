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

#include "globaltestenvironment.h"

#include "filestosendlistmodel.h"
#include "messagesadapter.h"

#include <QFile>
#include <QTemporaryDir>

namespace {
// A 1x1 GIF with a single frame: signature, screen descriptor, color table,
// graphic control extension, image descriptor, image data and trailer.
const QByteArray validGif = QByteArray::fromHex("474946383961" "01000100800000" "ffffff000000" "21f9040100000000"
                                                "2c000000000100010000" "0202440100" "3b");
// A GIF header and screen descriptor without any frame data: the format is
// recognized, but no frame can be decoded. QMovie never stops restarting
// such a movie in an AnimatedImage, which overflows the stack.
const QByteArray frameLessGif = QByteArray::fromHex("47494638396101000100000000");
// A PNG signature followed by garbage.
const QByteArray corruptPng = QByteArray::fromHex("89504e470d0a1a0a") + QByteArray(32, 'x');
} // namespace

class ImageMediaInfoFixture : public ::testing::Test
{
public:
    QString writeFile(const QString& name, const QByteArray& data)
    {
        const auto path = tempDir.filePath(name);
        QFile file(path);
        EXPECT_TRUE(file.open(QIODevice::WriteOnly));
        file.write(data);
        return path;
    }

    QVariantMap mediaInfo(const QString& name, const QByteArray& data)
    {
        MessagesAdapter messagesAdapter(globalEnv.settingsManager.data(),
                                        globalEnv.previewEngine.data(),
                                        globalEnv.lrcInstance.data());
        return messagesAdapter.getMediaInfo(writeFile(name, data));
    }

    QTemporaryDir tempDir;
};

/*!
 * WHEN  The media info of a decodable GIF is requested
 * THEN  It describes an animated image
 */
TEST_F(ImageMediaInfoFixture, DecodableGifIsAnAnimatedImage)
{
    const auto info = mediaInfo("valid.gif", validGif);

    EXPECT_TRUE(info["isAnimatedImage"].toBool());
}

/*!
 * WHEN  The media info of a GIF without any decodable frame is requested
 * THEN  It is not described as an image, so no AnimatedImage plays it
 */
TEST_F(ImageMediaInfoFixture, GifWithoutDecodableFrameIsNotAnImage)
{
    const auto info = mediaInfo("frameless.gif", frameLessGif);

    EXPECT_FALSE(info["isAnimatedImage"].toBool());
    EXPECT_FALSE(info["isImage"].toBool());
}

/*!
 * WHEN  The media info of an undecodable still image is requested
 * THEN  It is not described as an image
 */
TEST_F(ImageMediaInfoFixture, UndecodableStillImageIsNotAnImage)
{
    const auto info = mediaInfo("corrupt.png", corruptPng);

    EXPECT_FALSE(info["isAnimatedImage"].toBool());
    EXPECT_FALSE(info["isImage"].toBool());
}

/*!
 * WHEN  Files are added to the pending files to send
 * THEN  Only those with a decodable frame are previewed as images
 */
TEST_F(ImageMediaInfoFixture, OnlyDecodableFilesToSendArePreviewedAsImages)
{
    FilesToSendListModel model;
    model.addToPending(writeFile("valid.gif", validGif));
    model.addToPending(writeFile("frameless.gif", frameLessGif));
    model.addToPending(writeFile("corrupt.png", corruptPng));

    ASSERT_EQ(model.rowCount(), 3);
    EXPECT_TRUE(model.data(model.index(0), FilesToSend::Role::IsImage).toBool());
    EXPECT_FALSE(model.data(model.index(1), FilesToSend::Role::IsImage).toBool());
    EXPECT_FALSE(model.data(model.index(2), FilesToSend::Role::IsImage).toBool());
}
