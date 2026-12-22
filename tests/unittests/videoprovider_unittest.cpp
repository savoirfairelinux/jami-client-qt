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

#include "videoprovider.h"

#include <QSignalSpy>
#include <QThread>
#include <QVideoSink>

#include <atomic>
#include <memory>

namespace {
const QString kRendererId = QStringLiteral("videoprovider_unittest_renderer");

// Simulates the daemon video pipeline, which produces frames from its own thread.
void
produceFramesFromWorkerThread(AVModel& avModel, int frameCount)
{
    std::unique_ptr<QThread> worker(QThread::create([&avModel, frameCount] {
        Q_EMIT avModel.rendererStarted(kRendererId, QSize(16, 16));
        for (int i = 0; i < frameCount; ++i) {
            AVFrame frame {};
            if (avModel.useDirectRenderer())
                Q_EMIT avModel.frameBufferRequested(kRendererId, &frame);
            Q_EMIT avModel.frameUpdated(kRendererId);
        }
    }));
    worker->start();
    worker->wait();
}

void
stopRenderer(AVModel& avModel)
{
    Q_EMIT avModel.rendererStopped(kRendererId);
}
} // namespace

/*!
 * WHEN  The daemon produces a frame from a non-GUI thread
 * THEN  The subscribed video sink receives it in its own (GUI) thread,
 *       so it can't race with the sink's destruction
 */
TEST(VideoProviderTest, DeliversFramesInTheSinkThread)
{
    auto& avModel = globalEnv.lrcInstance->avModel();
    VideoProvider provider(avModel);
    QVideoSink sink;
    provider.subscribe(&sink, kRendererId);

    std::atomic<QThread*> deliveryThread {nullptr};
    QObject::connect(
        &sink,
        &QVideoSink::videoFrameChanged,
        &sink,
        [&deliveryThread] { deliveryThread = QThread::currentThread(); },
        Qt::DirectConnection);
    QSignalSpy frameSpy(&sink, &QVideoSink::videoFrameChanged);

    produceFramesFromWorkerThread(avModel, 1);

    ASSERT_TRUE(frameSpy.count() > 0 || frameSpy.wait(5000));
    EXPECT_EQ(deliveryThread.load(), sink.thread());

    provider.unsubscribe(&sink);
    stopRenderer(avModel);
}

/*!
 * WHEN  A video sink is destroyed while frames are pending delivery
 * THEN  The pending frames are dropped without touching the destroyed sink
 */
TEST(VideoProviderTest, DropsPendingFramesForDestroyedSinks)
{
    auto& avModel = globalEnv.lrcInstance->avModel();
    VideoProvider provider(avModel);
    auto* sink = new QVideoSink;
    provider.subscribe(sink, kRendererId);

    produceFramesFromWorkerThread(avModel, 3);
    delete sink;
    QCoreApplication::processEvents();

    // A second sink still receives frames.
    QVideoSink otherSink;
    provider.subscribe(&otherSink, kRendererId);
    QSignalSpy otherSpy(&otherSink, &QVideoSink::videoFrameChanged);
    produceFramesFromWorkerThread(avModel, 1);
    EXPECT_TRUE(otherSpy.count() > 0 || otherSpy.wait(5000));

    provider.unsubscribe(&otherSink);
    stopRenderer(avModel);
}

/*!
 * WHEN  A sink's videoFrameChanged handler unsubscribes the sink
 * THEN  The delivery doesn't deadlock and the sink stops receiving frames
 */
TEST(VideoProviderTest, AllowsUnsubscribingFromFrameHandler)
{
    auto& avModel = globalEnv.lrcInstance->avModel();
    VideoProvider provider(avModel);
    QVideoSink sink;
    provider.subscribe(&sink, kRendererId);

    QObject::connect(&sink, &QVideoSink::videoFrameChanged, &provider, [&provider, &sink] {
        provider.unsubscribe(&sink);
    });
    QSignalSpy frameSpy(&sink, &QVideoSink::videoFrameChanged);

    produceFramesFromWorkerThread(avModel, 1);
    ASSERT_TRUE(frameSpy.count() > 0 || frameSpy.wait(5000));

    // The sink must be resubscribable once unsubscribed from its own handler.
    provider.subscribe(&sink, kRendererId);
    provider.unsubscribe(&sink);
    stopRenderer(avModel);
}
