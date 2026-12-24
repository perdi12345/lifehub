import type { Metadata, Viewport } from "next";
import { Suspense } from "react";
import AuthProvider from "@/components/auth/AuthProvider";
import QueryProvider from "@/components/QueryProvider";
import ThemeProvider from "@/components/theme/ThemeProvider";
import "./globals.css";

export const metadata: Metadata = {
  title: "LifeHub — 生活管理ツール",
  description: "お金・メモ・ファイルをシンプルに管理",
  icons: {
    icon: [{ url: "/favicon.svg", type: "image/svg+xml", sizes: "any" }],
    shortcut: "/favicon.svg",
  },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="ja" suppressHydrationWarning>
      <body className="font-sans">
        <ThemeProvider>
          <QueryProvider>
            <Suspense
              fallback={
                <div className="flex min-h-screen items-center justify-center bg-surface-muted px-4 text-sm text-slate-500 dark:bg-slate-950 dark:text-slate-300">
                  読み込み中...
                </div>
              }
            >
              <AuthProvider>{children}</AuthProvider>
            </Suspense>
          </QueryProvider>
        </ThemeProvider>
      </body>
    </html>
  );
}
