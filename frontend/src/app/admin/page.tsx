"use client";

import { useState } from "react";
import AdminUserDetail from "@/components/admin/AdminUserDetail";
import { useAdminOverview, useAdminUsers } from "@/hooks/useApi";
import { getApiErrorMessage } from "@/lib/api";

const summaryItems = [
  { key: "user_count", label: "登録ユーザー" },
  { key: "asset_item_count", label: "資産項目" },
  { key: "asset_snapshot_count", label: "資産記録" },
  { key: "transaction_count", label: "取引" },
  { key: "memo_count", label: "メモ" },
  { key: "file_count", label: "ファイル" },
] as const;

function formatBytes(bytes: number) {
  if (bytes < 1024) return `${bytes} B`;
  const units = ["KB", "MB", "GB", "TB"];
  let value = bytes / 1024;
  let unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex += 1;
  }
  return `${value.toFixed(1)} ${units[unitIndex]}`;
}

function roleLabel(role: string) {
  if (role === "super_admin") return "スーパー管理者";
  if (role === "admin") return "管理者";
  return "一般ユーザー";
}

function formatLastSeen(value: string | null) {
  if (!value) return "接続時刻未記録";
  return `最終接続 ${new Date(value).toLocaleString("ja-JP")}`;
}

export default function AdminPage() {
  const [query, setQuery] = useState("");
  const [page, setPage] = useState(1);
  const [selectedUserId, setSelectedUserId] = useState<number | null>(null);
  const overview = useAdminOverview();
  const users = useAdminUsers(query, page);
  const totalPages = users.data?.meta.total_pages ?? 0;

  return (
    <div className="space-y-6">
      <header>
        <p className="text-sm font-medium text-brand-600 dark:text-brand-300">LifeHub 運営</p>
        <h1 className="mt-1 text-2xl font-display font-bold text-slate-900 dark:text-slate-50">管理者ページ</h1>
        <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">サービス全体の利用状況とユーザーアカウントを確認します。</p>
      </header>

      <section aria-label="全体の利用状況">
        <div className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-6">
          {summaryItems.map(({ key, label }) => (
            <article key={key} className="card min-w-0">
              <p className="text-xs font-medium text-slate-500 dark:text-slate-400">{label}</p>
              <p className="mt-2 text-2xl font-display font-bold text-slate-900 dark:text-slate-50">
                {overview.isLoading ? "—" : overview.data?.[key].toLocaleString("ja-JP") ?? "—"}
              </p>
            </article>
          ))}
        </div>
        {overview.data && (
          <p className="mt-3 text-sm text-slate-500 dark:text-slate-400">
            保存ファイル容量: <span className="font-semibold text-slate-700 dark:text-slate-200">{formatBytes(overview.data.file_storage_bytes)}</span>
          </p>
        )}
        {overview.isError && (
          <p role="alert" className="mt-3 rounded-xl bg-red-50 px-4 py-3 text-sm text-red-600 dark:bg-red-500/10 dark:text-red-300">
            {getApiErrorMessage(overview.error, "利用状況を取得できませんでした。")}
          </p>
        )}
      </section>

      <section className="card space-y-4">
        <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <h2 className="text-lg font-semibold text-slate-900 dark:text-slate-100">ユーザー</h2>
            <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">名前またはメールアドレスで検索できます。</p>
          </div>
          <label className="w-full sm:max-w-sm">
            <span className="sr-only">ユーザーを検索</span>
            <input
              type="search"
              value={query}
              onChange={(event) => {
                setQuery(event.target.value);
                setPage(1);
              }}
              className="input"
              placeholder="名前またはメールアドレス"
            />
          </label>
        </div>

        {users.isLoading && <p className="py-8 text-center text-sm text-slate-500">ユーザーを読み込み中...</p>}
        {users.isError && (
          <p role="alert" className="rounded-xl bg-red-50 px-4 py-3 text-sm text-red-600 dark:bg-red-500/10 dark:text-red-300">
            {getApiErrorMessage(users.error, "ユーザー一覧を取得できませんでした。")}
          </p>
        )}
        {users.data && users.data.users.length === 0 && (
          <p className="py-8 text-center text-sm text-slate-500 dark:text-slate-400">該当するユーザーはいません。</p>
        )}
        {users.data && users.data.users.length > 0 && (
          <>
            <div className="overflow-x-auto rounded-xl border border-slate-200 dark:border-slate-800">
              <table className="w-full min-w-[680px] text-left text-sm">
                <thead className="bg-slate-50 text-xs text-slate-500 dark:bg-slate-900 dark:text-slate-400">
                  <tr>
                    <th className="px-4 py-3 font-medium">ユーザー</th>
                    <th className="px-4 py-3 font-medium">権限</th>
                    <th className="px-4 py-3 font-medium">状態</th>
                    <th className="px-4 py-3 font-medium">登録日時</th>
                    <th className="px-4 py-3"><span className="sr-only">詳細</span></th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                  {users.data.users.map((user) => (
                    <tr key={user.id} className="bg-white dark:bg-slate-950">
                      <td className="px-4 py-3">
                        <p className="font-medium text-slate-900 dark:text-slate-100">{user.name}</p>
                        <p className="mt-0.5 text-xs text-slate-500 dark:text-slate-400">{user.email}</p>
                        <div className="mt-2 flex flex-wrap items-center gap-x-2 gap-y-1 text-xs">
                          <span
                            aria-hidden="true"
                            className={`h-2 w-2 shrink-0 rounded-full ${user.online ? "bg-emerald-500" : "bg-slate-400"}`}
                          />
                          <span className={user.online ? "font-semibold text-emerald-700 dark:text-emerald-300" : "font-medium text-slate-500 dark:text-slate-400"}>
                            {user.online ? "オンライン" : "オフライン"}
                          </span>
                          <span className="text-slate-400 dark:text-slate-500">{formatLastSeen(user.last_seen_at)}</span>
                        </div>
                      </td>
                      <td className="px-4 py-3 text-slate-600 dark:text-slate-300">{roleLabel(user.role)}</td>
                      <td className="px-4 py-3">
                        <span className={`rounded-full px-2.5 py-1 text-xs font-medium ${user.suspended_at ? "bg-red-50 text-red-600 dark:bg-red-500/10 dark:text-red-300" : "bg-emerald-50 text-emerald-700 dark:bg-emerald-500/10 dark:text-emerald-300"}`}>
                          {user.suspended_at ? "停止中" : "利用中"}
                        </span>
                      </td>
                      <td className="px-4 py-3 whitespace-nowrap text-slate-500 dark:text-slate-400">
                        {new Date(user.created_at).toLocaleString("ja-JP")}
                      </td>
                      <td className="px-4 py-3 text-right">
                        <button type="button" onClick={() => setSelectedUserId(user.id)} className="font-medium text-brand-600 hover:text-brand-700 dark:text-brand-300">
                          詳細
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
              <p className="text-xs text-slate-500 dark:text-slate-400">{users.data.meta.total_count.toLocaleString("ja-JP")} 件</p>
              <div className="flex items-center gap-2">
                <button type="button" className="btn-secondary" disabled={page <= 1} onClick={() => setPage((value) => value - 1)}>前へ</button>
                <span className="min-w-20 text-center text-sm text-slate-500 dark:text-slate-400">{page} / {Math.max(totalPages, 1)}</span>
                <button type="button" className="btn-secondary" disabled={page >= totalPages} onClick={() => setPage((value) => value + 1)}>次へ</button>
              </div>
            </div>
          </>
        )}
      </section>
      {selectedUserId !== null && (
        <AdminUserDetail userId={selectedUserId} onClose={() => setSelectedUserId(null)} />
      )}
    </div>
  );
}
