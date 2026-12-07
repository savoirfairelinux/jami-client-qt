/*
 * Copyright (C) 2019-2026 Savoir-faire Linux Inc.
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

#include <QAtomicInt>
#include <QImage>
#include <QObject>
#include <QQuickImageProvider>
#include <QThreadPool>

class LRCInstance;

/*
 * Produces the image of an AsyncImageResponse from a QThreadPool thread.
 * A null image is returned when no image can be produced for the request.
 */
class AsyncImageResponseRunnable
{
public:
    AsyncImageResponseRunnable(const QString& id, const QSize& requestedSize, LRCInstance* lrcInstance)
        : id_(id)
        , requestedSize_(requestedSize)
        , lrcInstance_(lrcInstance)
    {}
    virtual ~AsyncImageResponseRunnable() = default;

    virtual QImage produceImage() = 0;

protected:
    QString id_;
    QSize requestedSize_;
    LRCInstance* lrcInstance_;
};

/*
 * Responses are created in Qt Quick's image loading thread, which deletes
 * them only once their finished() signal has been handled. Each response is
 * thus always finished, even when cancelled or when no image could be
 * produced, and is never deleted by the thread pool. It stays alive until it
 * is finished, so the pool thread can safely post its completion to it, and
 * finished() is emitted from the image loading thread rather than from a
 * pool thread that has no control over the receivers' lifetime.
 */
template<typename T_Runnable>
class AsyncImageResponse : public QQuickImageResponse, public QRunnable
{
public:
    AsyncImageResponse(const QString& id, const QSize& requestedSize, QThreadPool* pool, LRCInstance* instance)
        : job_(id, requestedSize, instance)
    {
        setAutoDelete(false);
        pool->start(this);
    }

    void run() override
    {
        if (!cancelled_.loadAcquire())
            image_ = job_.produceImage();
        QMetaObject::invokeMethod(this, [this] { Q_EMIT finished(); }, Qt::QueuedConnection);
    }

    void cancel() override
    {
        cancelled_.storeRelease(1);
    }

    QQuickTextureFactory* textureFactory() const override
    {
        return QQuickTextureFactory::textureFactoryForImage(image_);
    }

private:
    T_Runnable job_;
    QImage image_;
    QAtomicInt cancelled_ {0};
};

class AsyncImageProviderBase : public QQuickAsyncImageProvider
{
public:
    AsyncImageProviderBase(LRCInstance* instance = nullptr)
        : QQuickAsyncImageProvider()
        , lrcInstance_(instance)
    {}

protected:
    LRCInstance* lrcInstance_ {nullptr};
    QThreadPool pool_;
};

class QuickImageProviderBase : public QQuickImageProvider
{
public:
    QuickImageProviderBase(QQuickImageProvider::ImageType type,
                           QQmlImageProviderBase::Flag flag,
                           LRCInstance* instance = nullptr)
        : QQuickImageProvider(type, flag)
        , lrcInstance_(instance)
    {}

protected:
    LRCInstance* lrcInstance_ {nullptr};
};
