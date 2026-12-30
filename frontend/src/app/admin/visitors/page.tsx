"use client";

import { useState } from "react";
import {
  Area,
  AreaChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { getApiErrorMessage } from "@/lib/api";
import { useAdminVisitors } from "@/hooks/useApi";

function formatDate(value: string) {
  return new Date(`${value}T12:00:00`).toLocaleDateString("ja-JP", {
    year: "numeric",
    month: "long",
    day: "numeric",
  });
}

export default function AdminVisitorsPage() {
  const [selectedDate, setSelectedDate] = useState("");
  const visitors = useAdminVisitors(selectedDate);
  const data = visitors.data;
  const detailDate = data?.selected_date ?? selectedDate;

  return (
    <div className="space-y-6">
      <header>
        <p className="text-sm font-medium text-brand-600 dark:text-brand-300">LifeHub 運営</p>
        <h1 className="mt-1 text-2xl font-display font-bold text-slate-900 dark:text-slate-50">訪問者</h1>
        <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
          認証済みアカウントから1件以上のAPIリクエストがあった日を、1アカウントにつき1訪問者として集計します。
        </p>
      </header>

      {visitors.isLoading && <p className="card py-8 text-center text-sm text-slate-500">訪問者数を読み込み中...</p>}
      {visitors.isError && (
        <p role="alert" className="rounded-xl bg-red-50 px-4 py-3 text-sm text-red-600 dark:bg-red-500/10 dark:text-red-300">
          {getApiErrorMessage(visitors.error, "訪問者数を取得できませんでした。")}
        </p>
      )}

      {data && (
        <>
          <section aria-label="訪問者の概要" className="grid gap-3 sm:grid-cols-3">
            <article className="card min-w-0">
              <p className="text-xs font-medium text-slate-500 dark:text-slate-400">今日の訪問者</p>
              <p className="mt-2 text-2xl font-display font-bold text-slate-900 dark:text-slate-50">
                {data.today_visitor_count.toLocaleString("ja-JP")}
              </p>
              <p className="mt-1 text-xs text-slate-400 dark:text-slate-500">アカウント数</p>
            </article>
            <article className="card min-w-0">
              <p className="text-xs font-medium text-slate-500 dark:text-slate-400">{formatDate(data.selected_date)} の訪問者</p>
              <p className="mt-2 text-2xl font-display font-bold text-slate-900 dark:text-slate-50">
                {data.selected_day.visitor_count.toLocaleString("ja-JP")}
              </p>
              <p className="mt-1 text-xs text-slate-400 dark:text-slate-500">同じアカウントの複数リクエストは1人として集計</p>
            </article>
            <article className="card min-w-0">
              <p className="text-xs font-medium text-slate-500 dark:text-slate-400">過去3年間の延べ訪問者</p>
              <p className="mt-2 text-2xl font-display font-bold text-slate-900 dark:text-slate-50">
                {data.total_visitor_days.toLocaleString("ja-JP")}
              </p>
              <p className="mt-1 text-xs text-slate-400 dark:text-slate-500">日ごとのアカウント数の合計</p>
            </article>
          </section>

          <section className="card space-y-4">
            <div>
              <h2 className="text-lg font-semibold text-slate-900 dark:text-slate-100">日別の訪問者数</h2>
              <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
                {formatDate(data.start_date)} から {formatDate(data.end_date)} まで
              </p>
            </div>
            <div className="h-72 min-w-0 sm:h-80" role="img" aria-label="過去3年間の日別訪問者数">
              <ResponsiveContainer width="100%" height="100%">
                <AreaChart data={data.by_day} margin={{ top: 8, right: 8, left: -20, bottom: 4 }}>
                  <CartesianGrid strokeDasharray="3 3" stroke="#e2e8f0" />
                  <XAxis
                    dataKey="date"
                    interval={30}
                    minTickGap={18}
                    tickFormatter={(value: string) => new Date(`${value}T12:00:00`).toLocaleDateString("ja-JP", { year: "2-digit", month: "numeric" })}
                    tick={{ fontSize: 11, fill: "#64748b" }}
                    tickLine={false}
                    axisLine={false}
                  />
                  <YAxis allowDecimals={false} width={42} tick={{ fontSize: 11, fill: "#64748b" }} tickLine={false} axisLine={false} />
                  <Tooltip
                    labelFormatter={(value) => formatDate(String(value))}
                    formatter={(value) => [Number(value).toLocaleString("ja-JP"), "訪問者"]}
                    contentStyle={{ borderRadius: 12, borderColor: "#e2e8f0", fontSize: 12 }}
                  />
                  <Area type="monotone" dataKey="count" stroke="#2563eb" strokeWidth={2} fill="#60a5fa" fillOpacity={0.18} />
                </AreaChart>
              </ResponsiveContainer>
            </div>
            <p className="text-xs leading-5 text-slate-500 dark:text-slate-400">
              アカウント別の訪問者記録はこの機能の公開後から蓄積されます。公開前のAPIアクセスはアカウントと紐づいていないため、過去分は復元できません。
            </p>
          </section>

          <section className="card space-y-4">
            <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
              <div>
                <h2 className="text-lg font-semibold text-slate-900 dark:text-slate-100">アカウント別のAPIリクエスト</h2>
                <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">選択日のアカウントごとに、メソッド・endpoint・statusをまとめています。</p>
              </div>
              <label className="w-full sm:max-w-xs">
                <span className="label">日付</span>
                <input
                  type="date"
                  className="input"
                  min={data.start_date}
                  max={data.end_date}
                  value={detailDate}
                  onChange={(event) => setSelectedDate(event.target.value)}
                />
              </label>
            </div>

            {data.selected_day.accounts.length === 0 ? (
              <p className="rounded-xl bg-slate-50 px-4 py-6 text-center text-sm text-slate-500 dark:bg-slate-950 dark:text-slate-400">
                この日の認証済みアカウントからのAPIリクエストはありません。
              </p>
            ) : (
              <div className="space-y-3">
                {data.selected_day.accounts.map((account) => (
                  <details key={`${account.user_id ?? account.user_email}-${account.user_email}`} className="group rounded-xl border border-slate-200 dark:border-slate-800">
                    <summary className="flex min-h-14 cursor-pointer list-none items-center justify-between gap-3 p-3 sm:px-4 [&::-webkit-details-marker]:hidden">
                      <span className="min-w-0">
                        <span className="block truncate text-sm font-semibold text-slate-900 dark:text-slate-100">{account.user_name}</span>
                        <span className="mt-0.5 block break-all text-xs text-slate-500 dark:text-slate-400">{account.user_email}</span>
                      </span>
                      <span className="shrink-0 rounded-full bg-brand-50 px-2.5 py-1 text-xs font-semibold text-brand-700 dark:bg-brand-500/10 dark:text-brand-200">
                        {account.request_count.toLocaleString("ja-JP")}件
                      </span>
                    </summary>
                    <div className="border-t border-slate-100 px-3 py-2 dark:border-slate-800 sm:px-4">
                      {account.requests.map((request) => (
                        <div key={`${request.http_method}-${request.endpoint}-${request.status}`} className="grid gap-1 border-b border-slate-100 py-3 last:border-0 dark:border-slate-800 sm:grid-cols-[auto_1fr_auto] sm:items-center sm:gap-3">
                          <span className="flex w-fit items-center gap-2">
                            <span className="rounded-md bg-slate-100 px-2 py-1 text-xs font-semibold text-slate-700 dark:bg-slate-800 dark:text-slate-200">{request.http_method}</span>
                            <span className={`rounded-md px-2 py-1 text-xs font-semibold ${request.status >= 400 ? "bg-red-50 text-red-700 dark:bg-red-500/10 dark:text-red-300" : "bg-emerald-50 text-emerald-700 dark:bg-emerald-500/10 dark:text-emerald-300"}`}>{request.status}</span>
                          </span>
                          <span className="break-all font-mono text-xs text-slate-600 dark:text-slate-300">{request.endpoint}</span>
                          <span className="text-xs text-slate-500 dark:text-slate-400">{request.count.toLocaleString("ja-JP")}件</span>
                        </div>
                      ))}
                    </div>
                  </details>
                ))}
              </div>
            )}
          </section>
        </>
      )}
    </div>
  );
}
