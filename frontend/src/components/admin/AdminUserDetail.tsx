"use client";

import { useEffect, useState } from "react";
import {
  useAdminDeleteUser,
  useAdminReactivateUser,
  useAdminSuspendUser,
  useAdminUpdateUserRole,
  useAdminUser,
} from "@/hooks/useApi";
import { getApiErrorMessage } from "@/lib/api";
import { useAuthStore } from "@/stores/authStore";
import type { UserRole } from "@/types";

interface Props {
  userId: number;
  onClose: () => void;
}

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

function roleLabel(role: UserRole) {
  if (role === "super_admin") return "スーパー管理者";
  if (role === "admin") return "管理者";
  return "一般ユーザー";
}

export default function AdminUserDetail({ userId, onClose }: Props) {
  const currentUser = useAuthStore((state) => state.user);
  const userQuery = useAdminUser(userId);
  const suspendUser = useAdminSuspendUser();
  const reactivateUser = useAdminReactivateUser();
  const updateRole = useAdminUpdateUserRole();
  const deleteUser = useAdminDeleteUser();
  const [selectedRole, setSelectedRole] = useState<UserRole>("member");
  const user = userQuery.data;
  const isSuperAdmin = currentUser?.role === "super_admin";
  const isProtected = !user || user.role === "super_admin" || user.id === currentUser?.id;
  const canManageTarget = Boolean(user && !isProtected && (isSuperAdmin || user.role === "member"));

  useEffect(() => {
    if (user) setSelectedRole(user.role);
  }, [user]);

  const runAccountAction = (action: "suspend" | "reactivate") => {
    if (!user) return;
    const message = action === "suspend"
      ? `${user.email} のアカウントを停止しますか？`
      : `${user.email} のアカウントを再開しますか？`;
    if (!window.confirm(message)) return;

    if (action === "suspend") suspendUser.mutate(user.id);
    else reactivateUser.mutate(user.id);
  };

  const runDelete = () => {
    if (!user || !window.confirm(`${user.email} と関連データ・保存ファイルを削除します。この操作は取り消せません。続けますか？`)) return;
    deleteUser.mutate(user.id, { onSuccess: onClose });
  };

  const actionError = suspendUser.error ?? reactivateUser.error ?? updateRole.error ?? deleteUser.error;

  return (
    <section className="card space-y-5" aria-label="ユーザー詳細">
      <div className="flex items-start justify-between gap-3">
        <div>
          <p className="text-sm text-slate-500 dark:text-slate-400">ユーザー ID: {userId}</p>
          <h2 className="mt-1 text-xl font-display font-bold text-slate-900 dark:text-slate-50">ユーザー詳細</h2>
        </div>
        <button type="button" className="btn-secondary" onClick={onClose}>閉じる</button>
      </div>

      {userQuery.isLoading && <p className="py-8 text-center text-sm text-slate-500">ユーザー情報を読み込み中...</p>}
      {userQuery.isError && <p role="alert" className="rounded-xl bg-red-50 px-4 py-3 text-sm text-red-600 dark:bg-red-500/10 dark:text-red-300">{getApiErrorMessage(userQuery.error, "ユーザー情報を取得できませんでした。")}</p>}
      {user && (
        <>
          <div>
            <p className="text-lg font-semibold text-slate-900 dark:text-slate-100">{user.name}</p>
            <p className="text-sm text-slate-600 dark:text-slate-300">{user.email}</p>
            <div className="mt-3 flex flex-wrap gap-2 text-xs">
              <span className="rounded-full bg-brand-50 px-3 py-1.5 font-medium text-brand-700 dark:bg-brand-500/10 dark:text-brand-200">{roleLabel(user.role)}</span>
              <span className={`rounded-full px-3 py-1.5 font-medium ${user.suspended_at ? "bg-red-50 text-red-600 dark:bg-red-500/10 dark:text-red-300" : "bg-emerald-50 text-emerald-700 dark:bg-emerald-500/10 dark:text-emerald-300"}`}>
                {user.suspended_at ? "停止中" : "利用中"}
              </span>
              <span className="rounded-full bg-slate-100 px-3 py-1.5 text-slate-600 dark:bg-slate-800 dark:text-slate-300">登録: {new Date(user.created_at).toLocaleString("ja-JP")}</span>
            </div>
          </div>

          <div>
            <h3 className="text-sm font-semibold text-slate-800 dark:text-slate-200">利用状況</h3>
            <p className="mt-1 text-xs text-slate-500 dark:text-slate-400">保存内容そのものは表示せず、件数と容量のみを表示します。</p>
            <div className="mt-3 grid grid-cols-2 gap-3 sm:grid-cols-3">
              {[
                ["資産項目", user.asset_item_count ?? 0],
                ["資産記録", user.asset_snapshot_count ?? 0],
                ["取引", user.transaction_count ?? 0],
                ["メモ", user.memo_count ?? 0],
                ["ファイル", user.file_count ?? 0],
                ["ファイル容量", formatBytes(user.file_storage_bytes ?? 0)],
              ].map(([label, value]) => (
                <div key={label} className="rounded-xl bg-slate-50 p-3 dark:bg-slate-900">
                  <p className="text-xs text-slate-500 dark:text-slate-400">{label}</p>
                  <p className="mt-1 font-semibold text-slate-900 dark:text-slate-100">{typeof value === "number" ? value.toLocaleString("ja-JP") : value}</p>
                </div>
              ))}
            </div>
          </div>

          <div className="space-y-4 border-t border-slate-100 pt-4 dark:border-slate-800">
            <div>
              <h3 className="text-sm font-semibold text-slate-800 dark:text-slate-200">アカウント操作</h3>
              <p className="mt-1 text-xs text-slate-500 dark:text-slate-400">停止すると既存のログイン状態も無効になります。</p>
            </div>
            {isProtected && <p className="rounded-xl bg-amber-50 px-4 py-3 text-sm text-amber-800 dark:bg-amber-500/10 dark:text-amber-200">スーパー管理者と操作中のアカウントは停止・削除できません。</p>}
            {user.role === "admin" && !isSuperAdmin && <p className="rounded-xl bg-amber-50 px-4 py-3 text-sm text-amber-800 dark:bg-amber-500/10 dark:text-amber-200">管理者アカウントの操作にはスーパー管理者権限が必要です。</p>}
            <div className="flex flex-wrap gap-2">
              {user.suspended_at ? (
                <button type="button" className="btn-primary" disabled={!canManageTarget || reactivateUser.isPending} onClick={() => runAccountAction("reactivate")}>
                  {reactivateUser.isPending ? "再開中..." : "アカウントを再開"}
                </button>
              ) : (
                <button type="button" className="btn-secondary" disabled={!canManageTarget || suspendUser.isPending} onClick={() => runAccountAction("suspend")}>
                  {suspendUser.isPending ? "停止中..." : "アカウントを停止"}
                </button>
              )}
              <button type="button" className="inline-flex items-center justify-center rounded-xl bg-red-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-red-700 disabled:cursor-not-allowed disabled:opacity-50" disabled={!canManageTarget || deleteUser.isPending} onClick={runDelete}>
                {deleteUser.isPending ? "削除中..." : "アカウントを削除"}
              </button>
            </div>

            {isSuperAdmin && !isProtected && (
              <div className="border-t border-slate-100 pt-4 dark:border-slate-800">
                <label className="label" htmlFor="admin-user-role">ユーザー権限</label>
                <div className="flex flex-col gap-2 sm:flex-row">
                  <select id="admin-user-role" className="input sm:max-w-xs" value={selectedRole} onChange={(event) => setSelectedRole(event.target.value as UserRole)}>
                    <option value="member">一般ユーザー</option>
                    <option value="admin">管理者</option>
                  </select>
                  <button type="button" className="btn-primary" disabled={selectedRole === user.role || updateRole.isPending} onClick={() => updateRole.mutate({ id: user.id, role: selectedRole })}>
                    {updateRole.isPending ? "更新中..." : "権限を更新"}
                  </button>
                </div>
              </div>
            )}
            {actionError && <p role="alert" className="rounded-xl bg-red-50 px-4 py-3 text-sm text-red-600 dark:bg-red-500/10 dark:text-red-300">{getApiErrorMessage(actionError, "操作に失敗しました。")}</p>}
          </div>
        </>
      )}
    </section>
  );
}
