"use client";

import { useEffect, useRef, useState } from "react";
import { Bell, ChevronDown, LogOut, Menu, Settings, User } from "lucide-react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import api from "@/lib/api";
import { useActivityLogStore } from "@/stores/activityLogStore";
import { useAuthStore } from "@/stores/authStore";

const pageLabels: Record<string, string> = {
  "/dashboard": "ダッシュボード",
  "/money": "資産管理",
  "/memos": "メモ",
  "/files": "ファイル管理",
  "/settings": "設定",
};

interface Props {
  onMenuClick: () => void;
  menuOpen: boolean;
}

export default function Header({ onMenuClick, menuOpen }: Props) {
  const router = useRouter();
  const pathname = usePathname();
  const user = useAuthStore((state) => state.user);
  const clearSession = useAuthStore((state) => state.clearSession);
  const activityItems = useActivityLogStore((state) => state.items);
  const [isLoggingOut, setIsLoggingOut] = useState(false);
  const [activityOpen, setActivityOpen] = useState(false);
  const [accountOpen, setAccountOpen] = useState(false);
  const activityRef = useRef<HTMLDivElement | null>(null);
  const accountRef = useRef<HTMLDivElement | null>(null);
  const currentLabel =
    Object.entries(pageLabels).find(([href]) => pathname === href || pathname.startsWith(`${href}/`))?.[1] ??
    "LifeHub";

  useEffect(() => {
    setActivityOpen(false);
    setAccountOpen(false);
  }, [pathname]);

  useEffect(() => {
    if (!activityOpen) return;

    const handlePointerDown = (event: MouseEvent) => {
      if (!activityRef.current?.contains(event.target as Node)) {
        setActivityOpen(false);
      }
    };

    window.addEventListener("mousedown", handlePointerDown);
    return () => window.removeEventListener("mousedown", handlePointerDown);
  }, [activityOpen]);

  useEffect(() => {
    if (!accountOpen) return;

    const handlePointerDown = (event: PointerEvent) => {
      if (!accountRef.current?.contains(event.target as Node)) {
        setAccountOpen(false);
      }
    };
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape") setAccountOpen(false);
    };

    window.addEventListener("pointerdown", handlePointerDown);
    window.addEventListener("keydown", handleKeyDown);
    return () => {
      window.removeEventListener("pointerdown", handlePointerDown);
      window.removeEventListener("keydown", handleKeyDown);
    };
  }, [accountOpen]);

  const accountRole = user?.role === "super_admin"
    ? "スーパー管理者"
    : user?.role === "admin"
      ? "管理者"
      : "一般ユーザー";

  const handleLogout = async () => {
    if (isLoggingOut) {
      return;
    }

    setIsLoggingOut(true);

    try {
      await api.delete("/auth/sign_out", { skipAuthRedirect: true });
    } catch {
      // ネットワーク失敗時でもクライアント側の認証状態は必ず破棄する
    } finally {
      clearSession();
      router.replace("/auth/login");
      setIsLoggingOut(false);
    }
  };

  return (
    <header className="sticky top-0 z-30 flex h-16 shrink-0 items-center justify-between border-b border-slate-100 bg-white/95 px-4 backdrop-blur dark:border-slate-800 dark:bg-slate-950/95 sm:px-6">
      <div className="flex min-w-0 items-center gap-3">
        <button
          onClick={onMenuClick}
          aria-expanded={menuOpen}
          aria-controls="app-sidebar"
          className="grid size-11 shrink-0 place-items-center rounded-xl p-0 text-slate-500 transition-colors hover:bg-slate-100 hover:text-slate-800 dark:text-slate-300 dark:hover:bg-slate-800 dark:hover:text-slate-100 lg:hidden"
          aria-label="メニューを開く"
        >
          <Menu size={18} />
        </button>
        <div className="min-w-0">
          <p className="truncate text-sm font-semibold text-slate-900 dark:text-slate-100 sm:text-base">{currentLabel}</p>
          <p className="hidden text-xs text-slate-400 dark:text-slate-500 sm:block">LifeHub</p>
        </div>
      </div>
      <div className="flex items-center gap-1 sm:gap-2">
        <div className="relative" ref={activityRef}>
          <button
            type="button"
            onClick={() => setActivityOpen((current) => !current)}
            className="btn-ghost relative size-11 shrink-0 justify-center rounded-xl p-0"
            aria-label="最近の操作を表示"
          >
            <Bell size={18} className="text-slate-500 dark:text-slate-200" />
            {activityItems.length > 0 && (
              <span className="absolute right-1.5 top-1.5 h-2 w-2 rounded-full bg-amber-400" />
            )}
          </button>
          {activityOpen && (
            <div className="fixed right-4 top-[4.75rem] z-40 w-[min(22rem,calc(100vw-2rem))] rounded-2xl border border-slate-200 bg-white p-4 shadow-xl dark:border-slate-800 dark:bg-slate-900 sm:absolute sm:right-0 sm:top-[calc(100%+0.75rem)]">
              <div className="flex items-center justify-between gap-3">
                <div>
                  <p className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                    最近の操作
                  </p>
                  <p className="mt-1 text-xs text-slate-500 dark:text-slate-400">
                    新しい順に最大4件まで表示します
                  </p>
                </div>
              </div>
              {activityItems.length === 0 ? (
                <p className="mt-4 rounded-xl bg-slate-50 px-3 py-4 text-sm text-slate-500 dark:bg-slate-950 dark:text-slate-400">
                  まだ操作履歴はありません
                </p>
              ) : (
                <div className="mt-4 space-y-2">
                  {activityItems.map((item) => (
                    <div
                      key={item.id}
                      className="rounded-xl border border-slate-200 px-3 py-3 dark:border-slate-800"
                    >
                      <p className="break-words text-sm text-slate-700 dark:text-slate-200">
                        {item.message}
                      </p>
                      <p className="mt-1 text-xs text-slate-400 dark:text-slate-500">
                        {new Date(item.created_at).toLocaleString("ja-JP", {
                          month: "numeric",
                          day: "numeric",
                          hour: "2-digit",
                          minute: "2-digit",
                        })}
                      </p>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}
        </div>
        <div className="relative" ref={accountRef}>
          <button
            type="button"
            onClick={() => setAccountOpen((current) => !current)}
            aria-expanded={accountOpen}
            aria-controls="account-menu"
            aria-label="ログイン中のアカウント情報を表示"
            className="flex min-h-11 max-w-[min(17rem,45vw)] items-center gap-2 rounded-xl px-2 py-1.5 text-left transition-colors hover:bg-slate-50 focus-visible:outline focus-visible:outline-2 focus-visible:outline-brand-600 dark:hover:bg-slate-900 sm:px-3"
          >
            <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-brand-100 dark:bg-brand-500/15">
              <User size={16} className="text-brand-600 dark:text-brand-300" />
            </span>
            <span className="hidden min-w-0 sm:block">
              <span className="block truncate text-sm font-medium text-slate-700 dark:text-slate-100">{user?.name ?? "ユーザー"}</span>
              <span className="block truncate text-xs text-slate-400 dark:text-slate-500">{user?.email ?? "ログイン中"}</span>
            </span>
            <ChevronDown size={14} aria-hidden="true" className="hidden shrink-0 text-slate-400 sm:block" />
          </button>
          {accountOpen && (
            <section
              id="account-menu"
              aria-label="ログイン中のアカウント情報"
              className="absolute -right-12 top-[calc(100%+0.75rem)] z-40 w-[min(20rem,calc(100vw-2rem))] rounded-2xl border border-slate-200 bg-white p-4 shadow-xl dark:border-slate-800 dark:bg-slate-900 sm:right-0"
            >
              <p className="text-xs font-medium text-slate-400 dark:text-slate-500">ログイン中のアカウント</p>
              <p className="mt-2 break-words text-sm font-semibold text-slate-900 dark:text-slate-100">{user?.name ?? "ユーザー"}</p>
              <p className="mt-1 break-all text-sm text-slate-600 dark:text-slate-300">{user?.email ?? "メールアドレス未取得"}</p>
              <p className="mt-3 inline-flex rounded-full bg-brand-50 px-2.5 py-1 text-xs font-medium text-brand-700 dark:bg-brand-500/10 dark:text-brand-200">
                {accountRole}
              </p>
              <Link
                href="/settings"
                onClick={() => setAccountOpen(false)}
                className="mt-4 flex min-h-11 items-center gap-2 rounded-xl border-t border-slate-100 pt-3 text-sm font-medium text-slate-600 transition-colors hover:text-brand-700 dark:border-slate-800 dark:text-slate-300 dark:hover:text-brand-200"
              >
                <Settings size={16} />
                アカウント設定
              </Link>
            </section>
          )}
        </div>
        <button
          onClick={handleLogout}
          disabled={isLoggingOut}
          className="btn-ghost min-w-11 justify-center rounded-xl px-2 text-sm font-medium text-slate-600 disabled:cursor-not-allowed disabled:opacity-60 sm:min-w-0 sm:px-3"
        >
          <span className="flex items-center gap-2">
            <LogOut size={16} />
            <span className="hidden sm:inline">{isLoggingOut ? "ログアウト中..." : "ログアウト"}</span>
          </span>
        </button>
      </div>
    </header>
  );
}
