/*
 *  Copyright (C) 2012-2026 Savoir-faire Linux Inc.
 *
 *  This library is free software; you can redistribute it and/or
 *  modify it under the terms of the GNU Lesser General Public
 *  License as published by the Free Software Foundation; either
 *  version 2.1 of the License, or (at your option) any later version.
 *
 *  This library is distributed in the hope that it will be useful,
 *  but WITHOUT ANY WARRANTY; without even the implied warranty of
 *  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
 *  Lesser General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License
 *  along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

#include "directrenderer.h"

#include "dbus/videomanager.h"
#include "videomanager_interface.h"

#include <QMutex>

#include <chrono>
#include <condition_variable>
#include <memory>
#include <mutex>
#include <utility>

namespace lrc {
namespace video {

using namespace lrc::api::video;

struct DirectRenderer::Impl : public QObject
{
    Q_OBJECT
public:
    /*
     * The sink target callbacks are invoked from daemon threads and may be
     * called after this object is destroyed (e.g. if the daemon sink cannot
     * be found by id when unregistering the target, leaving it registered).
     * The callbacks therefore only capture this shared guard, which is
     * detached when the renderer is destroyed.
     */
    struct TargetGuard
    {
        std::mutex mutex;
        std::condition_variable cv;
        Impl* impl {nullptr};
        int activeCalls {0};
        // Set while the renderer is being destroyed: no new buffer is pulled.
        bool closing {false};
        // A pulled buffer must be followed by a push to keep the
        // frameBufferRequested/frameUpdated sequence balanced.
        bool frameInFlight {false};
    };

    Impl(DirectRenderer* parent)
        : QObject(nullptr)
        , parent_(parent)
        , guard_(std::make_shared<TargetGuard>())
    {
        guard_->impl = this;
        configureTarget();
        if (!VideoManager::instance().registerSinkTarget(parent_->id(), target))
            qWarning() << "Cannot register " << parent_->id();
    };
    ~Impl()
    {
        drainTarget();
        VideoManager::instance().registerSinkTarget(parent_->id(), {});
        detachTarget();
        parent_->stopRendering();
    }

    // Stop pulling new buffers and let an outstanding pulled buffer be pushed
    // while the target is still registered, so unregistering cannot drop it.
    // The daemon pulls, scales and pushes under the same sink lock, so the
    // push normally follows immediately. Anything still pending after this is
    // cancelled by detachTarget().
    void drainTarget()
    {
        std::unique_lock lk(guard_->mutex);
        guard_->closing = true;
        if (!guard_->cv.wait_for(lk, std::chrono::seconds(1), [this] {
                return guard_->activeCalls == 0 && !guard_->frameInFlight;
            }))
            qWarning() << "Timed out waiting for pending frame of" << parent_->id();
    }

    // Called once the target is unregistered: wait for running callbacks to
    // return, then prevent any further callback from reaching this instance.
    // A pulled buffer that was never pushed is cancelled by emitting
    // frameUpdated, so the frameBufferRequested subscriber (VideoProvider)
    // releases the frame locks it holds until the matching frameUpdated.
    void detachTarget()
    {
        bool cancelFrame = false;
        {
            std::unique_lock lk(guard_->mutex);
            guard_->cv.wait(lk, [this] { return guard_->activeCalls == 0; });
            guard_->impl = nullptr;
            cancelFrame = std::exchange(guard_->frameInFlight, false);
        }
        if (cancelFrame) {
            qWarning() << "Cancelling pending frame of" << parent_->id();
            Q_EMIT parent_->frameUpdated();
        }
    }

    // sink target callbacks
    void configureTarget()
    {
        std::weak_ptr<TargetGuard> weakGuard = guard_;
        target.pull = [weakGuard]() -> libjami::FrameBuffer {
            auto guard = weakGuard.lock();
            if (!guard)
                return nullptr;
            Impl* impl = nullptr;
            {
                std::lock_guard lk(guard->mutex);
                if (!guard->impl || guard->closing)
                    return nullptr;
                impl = guard->impl;
                guard->activeCalls++;
            }
            auto buffer = impl->pullCallback();
            {
                std::lock_guard lk(guard->mutex);
                guard->activeCalls--;
                guard->frameInFlight = static_cast<bool>(buffer);
            }
            guard->cv.notify_all();
            return buffer;
        };
        target.push = [weakGuard](libjami::FrameBuffer buf) {
            auto guard = weakGuard.lock();
            if (!guard)
                return;
            Impl* impl = nullptr;
            {
                std::lock_guard lk(guard->mutex);
                if (!guard->impl)
                    return;
                impl = guard->impl;
                guard->activeCalls++;
            }
            impl->pushCallback(std::move(buf));
            {
                std::lock_guard lk(guard->mutex);
                guard->activeCalls--;
                guard->frameInFlight = false;
            }
            guard->cv.notify_all();
        };
    };

    libjami::FrameBuffer pullCallback()
    {
        QMutexLocker lk(&mutex);
        if (!frameBufferPtr) {
            frameBufferPtr.reset(av_frame_alloc());
        }

        // Clear any stale buffer description (e.g. left over from a previous
        // push) so that an unanswered request is never mistaken for a valid
        // client-provided buffer.
        frameBufferPtr->format = AV_PIX_FMT_NONE;
        frameBufferPtr->data[0] = nullptr;
        frameBufferPtr->linesize[0] = 0;

        // A response to this signal should be used to provide client
        // allocated buffer specs via the AVFrame structure.
        // Important: Subscription to this signal MUST be synchronous(Qt::DirectConnection).
        Q_EMIT parent_->frameBufferRequested(frameBufferPtr.get());

        if (frameBufferPtr->format == AV_PIX_FMT_NONE) {
            return nullptr;
        }

        return std::move(frameBufferPtr);
    };

    void pushCallback(libjami::FrameBuffer buf)
    {
        {
            QMutexLocker lk(&mutex);
            frameBufferPtr = std::move(buf);
        }

        parent_->updateFpsTracker();
        Q_EMIT parent_->frameUpdated();
    };

private:
    DirectRenderer* parent_;
    std::shared_ptr<TargetGuard> guard_;

public:
    libjami::SinkTarget target;
    FpsTracker fpsTracker;
    QMutex mutex;
    libjami::FrameBuffer frameBufferPtr;
};

DirectRenderer::DirectRenderer(const QString& id, const QSize& res)
    : Renderer(id, res)
    , pimpl_(std::make_unique<DirectRenderer::Impl>(this))
{}

DirectRenderer::~DirectRenderer() {}

void
DirectRenderer::startRendering()
{
    Q_EMIT started(size());
}

void
DirectRenderer::stopRendering()
{
    Q_EMIT stopped();
}

Frame
DirectRenderer::currentFrame() const
{
    return {};
}

} // namespace video
} // namespace lrc

#include "moc_directrenderer.cpp"
#include "directrenderer.moc"
