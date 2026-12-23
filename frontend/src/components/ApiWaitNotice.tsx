"use client";

import { useEffect, useState, useSyncExternalStore } from "react";
import { getApiRequestCount, subscribeToApiRequestCount } from "@/lib/api";

const API_WAIT_NOTICE_DELAY_MS = 2000;

export default function ApiWaitNotice() {
  const activeRequestCount = useSyncExternalStore(
    subscribeToApiRequestCount,
    getApiRequestCount,
    () => 0
  );
  const hasActiveRequests = activeRequestCount > 0;
  const [isVisible, setIsVisible] = useState(false);

  useEffect(() => {
    if (!hasActiveRequests) {
      setIsVisible(false);
      return;
    }

    const timeoutId = window.setTimeout(() => {
      setIsVisible(true);
    }, API_WAIT_NOTICE_DELAY_MS);

    return () => window.clearTimeout(timeoutId);
  }, [hasActiveRequests]);

  if (!isVisible) return null;

  return (
    <div className="fixed inset-0 z-[100] flex items-center justify-center bg-surface-muted/95 px-5 dark:bg-slate-950/95">
      <section
        role="status"
        aria-live="polite"
        aria-atomic="true"
        className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 text-center shadow-xl dark:border-slate-800 dark:bg-slate-900 sm:p-8"
      >
        <span
          aria-hidden="true"
          className="mx-auto block h-10 w-10 animate-spin rounded-full border-4 border-slate-200 border-t-brand-500 motion-reduce:animate-none dark:border-slate-700 dark:border-t-brand-300"
        />
        <h1 className="mt-5 font-display text-lg font-semibold text-slate-900 dark:text-slate-100">
          データベースに接続しています
        </h1>
        <p className="mt-2 text-sm leading-6 text-slate-600 dark:text-slate-300">
          しばらくアクセスがなかった場合は、データベースの起動に時間がかかることがあります。接続できるまでこのままお待ちください。
        </p>
      </section>
    </div>
  );
}
