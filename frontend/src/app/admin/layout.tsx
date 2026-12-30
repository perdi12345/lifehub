"use client";

import { useEffect } from "react";
import { useRouter } from "next/navigation";
import AppShell from "@/components/layout/AppShell";
import { useAuthStore } from "@/stores/authStore";

export default function AdminLayout({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const user = useAuthStore((state) => state.user);

  useEffect(() => {
    if (user?.role === "member") router.replace("/dashboard");
  }, [router, user?.role]);

  if (user?.role === "member" || !user?.role) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-surface-muted px-4 text-sm text-slate-500 dark:bg-slate-950 dark:text-slate-300">
        管理者権限を確認しています...
      </div>
    );
  }

  return <AppShell>{children}</AppShell>;
}
