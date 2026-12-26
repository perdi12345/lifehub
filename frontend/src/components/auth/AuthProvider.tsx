"use client";

import { useEffect, useState } from "react";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import axios from "axios";
import api, { getApiErrorMessage } from "@/lib/api";
import {
  buildLoginRedirectPath,
  getPostAuthRedirectPath,
  isPublicAuthPath,
  isPublicRoute,
} from "@/lib/auth";
import { useAuthStore } from "@/stores/authStore";
import ApiWaitNotice from "@/components/ApiWaitNotice";
import type { User } from "@/types";

export default function AuthProvider({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const pathname = usePathname();
  const searchParams = useSearchParams();
  const search = searchParams.toString();
  const nextPath = searchParams.get("next");
  const isPublicAuthPage = isPublicAuthPath(pathname);
  const isPublicPath = isPublicRoute(pathname);

  const hasHydrated = useAuthStore((state) => state.hasHydrated);
  const status = useAuthStore((state) => state.status);
  const token = useAuthStore((state) => state.token);
  const user = useAuthStore((state) => state.user);
  const setCurrentUser = useAuthStore((state) => state.setCurrentUser);
  const clearSession = useAuthStore((state) => state.clearSession);
  const [restoreError, setRestoreError] = useState<string | null>(null);
  const [restoreAttempt, setRestoreAttempt] = useState(0);
  const isRestoringUser = hasHydrated && Boolean(token) && status === "checking" && !user;
  const isRefreshingUserRole = hasHydrated && Boolean(token) && status === "authenticated" && Boolean(user) && !user?.role;
  const isValidatingPublicSession =
    hasHydrated && Boolean(token) && status === "authenticated" && isPublicAuthPage;
  const isCheckingSession = isRestoringUser || isRefreshingUserRole || isValidatingPublicSession;

  useEffect(() => {
    if (!hasHydrated) {
      return;
    }

    if (!token) {
      if (!isPublicPath) {
        router.replace(buildLoginRedirectPath(pathname, search ? `?${search}` : ""));
      }

      return;
    }

    if (status === "authenticated") {
      if (!isPublicAuthPage) {
        if (user?.role) {
          return;
        }

        let cancelled = false;
        setRestoreError(null);

        const refreshStoredUser = async () => {
          try {
            const response = await api.get<User>("/me", { skipAuthRedirect: true });
            if (cancelled) return;

            const currentAuth = useAuthStore.getState();
            if (currentAuth.token === token && currentAuth.status === "authenticated") {
              setCurrentUser(response.data);
            }
          } catch (error) {
            if (cancelled) return;

            const currentAuth = useAuthStore.getState();
            if (currentAuth.token !== token || currentAuth.status !== "authenticated") return;

            if (axios.isAxiosError(error) && ![401, 403].includes(error.response?.status ?? 0)) {
              setRestoreError(
                getApiErrorMessage(error, "ユーザー情報を確認できませんでした。接続を確認して再試行してください.")
              );
              return;
            }

            clearSession();
            router.replace(buildLoginRedirectPath(pathname, search ? `?${search}` : ""));
          }
        };

        void refreshStoredUser();

        return () => {
          cancelled = true;
        };
      }

      if (!isPublicAuthPage) {
        return;
      }

      let cancelled = false;
      setRestoreError(null);

      const validateStoredSession = async () => {
        try {
          await api.get<User>("/me", { skipAuthRedirect: true });

          if (cancelled) {
            return;
          }

          const currentAuth = useAuthStore.getState();
          if (currentAuth.token !== token || currentAuth.status !== "authenticated") {
            return;
          }

          router.replace(getPostAuthRedirectPath(nextPath));
        } catch (error) {
          if (cancelled) {
            return;
          }

          const currentAuth = useAuthStore.getState();
          if (currentAuth.token !== token || currentAuth.status !== "authenticated") {
            return;
          }

          if (axios.isAxiosError(error) && error.response?.status !== 401) {
            setRestoreError(
              getApiErrorMessage(
                error,
                "ログイン状態を確認できませんでした。接続を確認して再試行してください。"
              )
            );
            return;
          }

          clearSession();
        }
      };

      void validateStoredSession();

      return () => {
        cancelled = true;
      };
    }

    if (status !== "checking" || user) {
      return;
    }

    let cancelled = false;
    setRestoreError(null);

    const restoreCurrentUser = async () => {
      try {
        const response = await api.get<User>("/me", { skipAuthRedirect: true });

        if (cancelled) {
          return;
        }

        setCurrentUser(response.data);

        if (isPublicAuthPage) {
          router.replace(getPostAuthRedirectPath(nextPath));
        }
      } catch (error) {
        if (cancelled) {
          return;
        }

        const currentAuth = useAuthStore.getState();
        if (currentAuth.token !== token || currentAuth.status !== "checking") {
          return;
        }

        if (axios.isAxiosError(error) && error.response?.status !== 401) {
          setRestoreError(
            getApiErrorMessage(
              error,
              "ユーザー情報を確認できませんでした。接続を確認して再試行してください。"
            )
          );
          return;
        }

        clearSession();

        if (!isPublicPath) {
          router.replace(buildLoginRedirectPath(pathname, search ? `?${search}` : ""));
        }
      }
    };

    void restoreCurrentUser();

    return () => {
      cancelled = true;
    };
  }, [
    clearSession,
    hasHydrated,
    isPublicAuthPage,
    isPublicPath,
    nextPath,
    pathname,
    router,
    search,
    setCurrentUser,
    status,
    token,
    user,
    restoreAttempt,
  ]);

  if (isCheckingSession && restoreError) {
    return (
      <>
        <div className="flex min-h-screen items-center justify-center bg-surface-muted px-4 dark:bg-slate-950">
          <section role="alert" className="card w-full max-w-md text-center">
            <h1 className="font-display text-lg font-semibold text-slate-900 dark:text-slate-100">
              サーバーに接続できませんでした
            </h1>
            <p className="mt-2 text-sm leading-6 text-slate-600 dark:text-slate-300">
              {restoreError}
            </p>
            <button
              type="button"
              className="btn-primary mt-5 justify-center"
              onClick={() => setRestoreAttempt((attempt) => attempt + 1)}
            >
              もう一度接続する
            </button>
          </section>
        </div>
        <ApiWaitNotice />
      </>
    );
  }

  if (!isPublicPath && (!hasHydrated || status !== "authenticated")) {
    return (
      <>
        <div className="flex min-h-screen items-center justify-center bg-surface-muted px-4 text-sm text-slate-500 dark:bg-slate-950 dark:text-slate-300">
          認証状態を確認しています...
        </div>
        <ApiWaitNotice />
      </>
    );
  }

  return (
    <>
      {children}
      <ApiWaitNotice />
    </>
  );
}
