import { useEffect, useRef, useState } from 'react';
import { useApp } from '../context/AppContext';
import {
  hasFailedImage,
  hasLoadedImage,
  markImageFailed,
  markImageLoaded,
  resolveFallbackImageSrc,
  resolveInitialImageSrc,
} from '../utils/imageUtils';

const SLOW_IMAGE_TIMEOUT_MS = 7000;

export function ArticleImage({
  src,
  alt,
  priority = false,
  width,
  height,
  className = '',
  fallbackSrc = '/assets/icons/ic_news.png',
  showShimmer = true,
}: {
  src: string;
  alt: string;
  priority?: boolean;
  width?: number;
  height?: number;
  className?: string;
  fallbackSrc?: string;
  showShimmer?: boolean;
}) {
  const { isOnline, onlineRecoveryCount } = useApp();
  const initialSrc = resolveInitialImageSrc(src);

  const [currentSrc, setCurrentSrc] = useState<string>(initialSrc);
  const [loaded, setLoaded] = useState<boolean>(() =>
    initialSrc ? hasLoadedImage(initialSrc) : false,
  );
  const [failed, setFailed] = useState<boolean>(
    () => !initialSrc || hasFailedImage(src),
  );

  const imgRef = useRef<HTMLImageElement | null>(null);
  const lastRecoveryRef = useRef<number>(onlineRecoveryCount);

  // Sync when article image URL changes
  useEffect(() => {
    const next = resolveInitialImageSrc(src);
    setCurrentSrc(next);
    setLoaded(next ? hasLoadedImage(next) : false);
    setFailed(!next || hasFailedImage(src));
  }, [src]);

  // If image was already decoded from browser disk/memory cache on mount, mark loaded immediately
  useEffect(() => {
    const el = imgRef.current;
    if (el && el.complete && el.naturalWidth > 0 && currentSrc) {
      markImageLoaded(currentSrc);
      setLoaded(true);
      setFailed(false);
    }
  }, [currentSrc]);

  // Retry failed images automatically once internet connectivity recovers
  useEffect(() => {
    if (onlineRecoveryCount === lastRecoveryRef.current) return;
    lastRecoveryRef.current = onlineRecoveryCount;
    if (!failed || !src) return;
    const retrySrc = resolveInitialImageSrc(src);
    if (!retrySrc) return;
    setFailed(false);
    setLoaded(false);
    setCurrentSrc(retrySrc);
  }, [failed, onlineRecoveryCount, src]);

  // Prevent eager/above-the-fold images from hanging forever on slow publisher servers
  useEffect(() => {
    if (!priority || !isOnline || loaded || failed || !currentSrc) return;
    const timer = window.setTimeout(() => {
      const nextFallback = resolveFallbackImageSrc(src, currentSrc);
      if (nextFallback) {
        setCurrentSrc(nextFallback);
      } else {
        markImageFailed(src);
        setFailed(true);
      }
    }, SLOW_IMAGE_TIMEOUT_MS);
    return () => window.clearTimeout(timer);
  }, [currentSrc, failed, isOnline, loaded, priority, src]);

  const handleLoad = () => {
    if (currentSrc) {
      markImageLoaded(currentSrc);
    }
    setLoaded(true);
    setFailed(false);
  };

  const handleError = () => {
    // While offline, avoid a futile proxy round-trip and wait for onlineRecoveryCount
    if (!isOnline) {
      setFailed(true);
      return;
    }
    const nextFallback = resolveFallbackImageSrc(src, currentSrc);
    if (nextFallback) {
      setCurrentSrc(nextFallback);
      return;
    }
    markImageFailed(src);
    setFailed(true);
  };

  if (failed || !currentSrc) {
    return (
      <img
        src={fallbackSrc}
        alt={alt}
        width={width}
        height={height}
        decoding="async"
        className={className}
      />
    );
  }

  return (
    <>
      {showShimmer && !loaded && <div className="shimmer-bg absolute inset-0" />}
      <img
        ref={imgRef}
        src={currentSrc}
        alt={alt}
        width={width}
        height={height}
        loading={priority ? 'eager' : 'lazy'}
        decoding="async"
        fetchPriority={priority ? 'high' : 'low'}
        referrerPolicy="no-referrer"
        onLoad={handleLoad}
        onError={handleError}
        className={`${className} transition-opacity duration-200 ${
          loaded ? 'opacity-100' : 'opacity-0'
        }`}
      />
    </>
  );
}
