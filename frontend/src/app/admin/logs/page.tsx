"use client";

import { useState } from "react";
import { getApiErrorMessage } from "@/lib/api";
import { useAdminAccessCounts, useAdminUserOperationLogs } from "@/hooks/useApi";

export default function AdminLogsPage() {
  const [page, setPage] = useState(1);
  const operations = useAdminUserOperationLogs(page);
  const access = useAdminAccessCounts(30);
  const totalPages = operations.data?.meta.total_pages ?? 0;

  return (
    <div className="space-y-6">
      <header>
        <p className="text-sm font-medium text-brand-600 dark:text-brand-300">LifeHub 運営</p>
        <h1 className="mt-1 text-2xl font-display font-bold text-slate-900 dark:text-slate-50">ログ</h1>
        <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">ユーザーの変更操作と API アクセス数を分けて確認できます。</p>
      </header>

      <section className="card space-y-4">
        <div>
          <h2 className="text-lg font-semibold text-slate-900 dark:text-slate-100">ユーザー操作ログ</h2>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">登録やデータの作成・更新・削除などの操作です。リクエスト本文は保存していません。</p>
        </div>
        {operations.isLoading && <p className="py-8 text-center text-sm text-slate-500">操作ログを読み込み中...</p>}
        {operations.isError && <p role="alert" className="rounded-xl bg-red-50 px-4 py-3 text-sm text-red-600 dark:bg-red-500/10 dark:text-red-300">{getApiErrorMessage(operations.error, "操作ログを取得できませんでした。")}</p>}
        {operations.data && operations.data.logs.length === 0 && <p className="py-8 text-center text-sm text-slate-500 dark:text-slate-400">操作ログはまだありません。</p>}
        {operations.data && operations.data.logs.length > 0 && (
          <>
            <div className="overflow-x-auto rounded-xl border border-slate-200 dark:border-slate-800">
              <table className="w-full min-w-[760px] text-left text-sm">
                <thead className="bg-slate-50 text-xs text-slate-500 dark:bg-slate-900 dark:text-slate-400">
                  <tr>
                    <th className="px-4 py-3 font-medium">日時</th>
                    <th className="px-4 py-3 font-medium">ユーザー</th>
                    <th className="px-4 py-3 font-medium">操作</th>
                    <th className="px-4 py-3 font-medium">endpoint</th>
                    <th className="px-4 py-3 font-medium">status</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                  {operations.data.logs.map((log) => (
                    <tr key={log.id} className="bg-white dark:bg-slate-950">
                      <td className="whitespace-nowrap px-4 py-3 text-slate-500 dark:text-slate-400">{new Date(log.occurred_at).toLocaleString("ja-JP")}</td>
                      <td className="px-4 py-3 text-slate-700 dark:text-slate-200">{log.user_email || "未認証"}</td>
                      <td className="px-4 py-3"><span className="rounded-md bg-slate-100 px-2 py-1 text-xs font-semibold dark:bg-slate-800">{log.http_method}</span></td>
                      <td className="px-4 py-3 font-mono text-xs text-slate-600 dark:text-slate-300">{log.endpoint}</td>
                      <td className="px-4 py-3 text-slate-600 dark:text-slate-300">{log.status}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
              <p className="text-xs text-slate-500 dark:text-slate-400">全 {operations.data.meta.total_count.toLocaleString("ja-JP")} 件</p>
              <div className="flex items-center gap-2">
                <button type="button" className="btn-secondary" disabled={page <= 1} onClick={() => setPage((value) => value - 1)}>前へ</button>
                <span className="min-w-20 text-center text-sm text-slate-500 dark:text-slate-400">{page} / {Math.max(totalPages, 1)}</span>
                <button type="button" className="btn-secondary" disabled={page >= totalPages} onClick={() => setPage((value) => value + 1)}>次へ</button>
              </div>
            </div>
          </>
        )}
      </section>

      <section className="card space-y-4">
        <div className="flex flex-col gap-1 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <h2 className="text-lg font-semibold text-slate-900 dark:text-slate-100">アクセス数集計</h2>
            <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">GET を含む API request の直近30日間の集計です。OPTIONS は含みません。</p>
          </div>
          {access.data && <p className="text-sm text-slate-600 dark:text-slate-300">合計 <span className="font-bold text-slate-900 dark:text-slate-50">{access.data.total_count.toLocaleString("ja-JP")}</span> 件</p>}
        </div>
        {access.isLoading && <p className="py-8 text-center text-sm text-slate-500">アクセス数を読み込み中...</p>}
        {access.isError && <p role="alert" className="rounded-xl bg-red-50 px-4 py-3 text-sm text-red-600 dark:bg-red-500/10 dark:text-red-300">{getApiErrorMessage(access.error, "アクセス数を取得できませんでした。")}</p>}
        {access.data && access.data.total_count === 0 && <p className="py-8 text-center text-sm text-slate-500 dark:text-slate-400">対象期間のアクセスはありません。</p>}
        {access.data && access.data.total_count > 0 && (
          <div className="grid gap-5 xl:grid-cols-2">
            <div>
              <h3 className="mb-2 text-sm font-semibold text-slate-800 dark:text-slate-200">日別</h3>
              <div className="max-h-96 overflow-auto rounded-xl border border-slate-200 dark:border-slate-800">
                <table className="w-full text-left text-sm">
                  <thead className="sticky top-0 bg-slate-50 text-xs text-slate-500 dark:bg-slate-900 dark:text-slate-400">
                    <tr><th className="px-3 py-2.5 font-medium">日付</th><th className="px-3 py-2.5 text-right font-medium">件数</th></tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                    {access.data.by_day.map((row) => <tr key={row.date}><td className="px-3 py-2.5 text-slate-600 dark:text-slate-300">{row.date}</td><td className="px-3 py-2.5 text-right font-medium text-slate-900 dark:text-slate-100">{row.count.toLocaleString("ja-JP")}</td></tr>)}
                  </tbody>
                </table>
              </div>
            </div>
            <div>
              <h3 className="mb-2 text-sm font-semibold text-slate-800 dark:text-slate-200">HTTP メソッド・endpoint 別（上位50件）</h3>
              <div className="max-h-96 overflow-auto rounded-xl border border-slate-200 dark:border-slate-800">
                <table className="w-full min-w-[360px] text-left text-sm">
                  <thead className="sticky top-0 bg-slate-50 text-xs text-slate-500 dark:bg-slate-900 dark:text-slate-400">
                    <tr><th className="px-3 py-2.5 font-medium">メソッド</th><th className="px-3 py-2.5 font-medium">endpoint</th><th className="px-3 py-2.5 text-right font-medium">件数</th></tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                    {access.data.by_endpoint.slice(0, 50).map((row) => <tr key={`${row.http_method}-${row.endpoint}`}><td className="px-3 py-2.5"><span className="rounded-md bg-slate-100 px-2 py-1 text-xs font-semibold dark:bg-slate-800">{row.http_method}</span></td><td className="break-all px-3 py-2.5 font-mono text-xs text-slate-600 dark:text-slate-300">{row.endpoint}</td><td className="px-3 py-2.5 text-right font-medium text-slate-900 dark:text-slate-100">{row.count.toLocaleString("ja-JP")}</td></tr>)}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}
      </section>
    </div>
  );
}
