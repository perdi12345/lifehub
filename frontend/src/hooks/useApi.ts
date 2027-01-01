import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import axios from "axios";
import api from "@/lib/api";
import { DIRECT_S3_UPLOAD_ENABLED } from "@/lib/fileUpload";
import type {
  AssetItem,
  AssetForm,
  AssetSnapshot,
  AssetSnapshotForm,
  AssetSnapshotBatchForm,
  Memo,
  MemoForm,
  FileItem,
  MessageResponse,
  PasswordForm,
  ProfileForm,
  RecordResetFeature,
  UserResponse,
  DashboardData,
  DirectUploadSession,
  AdminAccessCounts,
  AdminVisitors,
  AdminOverview,
  AdminUser,
  AdminUserPage,
  UserOperationLogPage,
  UserRole,
} from "@/types";

function invalidateDashboardQuery(qc: ReturnType<typeof useQueryClient>) {
  qc.invalidateQueries({ queryKey: ["dashboard"] });
}

function invalidateAssetQueries(qc: ReturnType<typeof useQueryClient>) {
  qc.invalidateQueries({ queryKey: ["assets"] });
  qc.invalidateQueries({ queryKey: ["asset_snapshots"] });
  invalidateDashboardQuery(qc);
}

export function useDashboard() {
  return useQuery<DashboardData>({
    queryKey: ["dashboard"],
    queryFn: () => api.get("/dashboard").then((r) => r.data),
  });
}

// ─── Assets ────────────────────────────────────────────────────
export function useAssets() {
  return useQuery<AssetItem[]>({
    queryKey: ["assets"],
    queryFn: () => api.get("/assets").then((r) => r.data),
  });
}

export function useCreateAsset() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (data: AssetForm) =>
      api.post("/assets", { asset: data }).then((r) => r.data),
    onSuccess: () => invalidateAssetQueries(qc),
  });
}

export function useUpdateAsset() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ id, data }: { id: number; data: AssetForm }) =>
      api.put(`/assets/${id}`, { asset: data }).then((r) => r.data),
    onSuccess: () => invalidateAssetQueries(qc),
  });
}

export function useDeleteAsset() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (id: number) => api.delete(`/assets/${id}`),
    onSuccess: () => invalidateAssetQueries(qc),
  });
}

export function useAssetSnapshots(assetItemId?: number) {
  return useQuery<AssetSnapshot[]>({
    queryKey: ["asset_snapshots", assetItemId ?? "all"],
    queryFn: () =>
      api
        .get("/asset_snapshots", {
          params: assetItemId ? { asset_item_id: assetItemId } : {},
        })
        .then((r) => r.data),
  });
}

export function useCreateAssetSnapshot() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (data: AssetSnapshotForm) =>
      api.post("/asset_snapshots", { asset_snapshot: data }).then((r) => r.data),
    onSuccess: () => invalidateAssetQueries(qc),
  });
}

export function useCreateAssetSnapshotBatch() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (data: AssetSnapshotBatchForm) =>
      api.post("/asset_snapshots/bulk_create", { asset_snapshot_batch: data }).then((r) => r.data),
    onSuccess: () => invalidateAssetQueries(qc),
  });
}

export function useUpdateAssetSnapshot() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ id, data }: { id: number; data: Partial<AssetSnapshotForm> }) =>
      api.put(`/asset_snapshots/${id}`, { asset_snapshot: data }).then((r) => r.data),
    onSuccess: () => invalidateAssetQueries(qc),
  });
}

export function useDeleteAssetSnapshot() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (id: number) => api.delete(`/asset_snapshots/${id}`),
    onSuccess: () => invalidateAssetQueries(qc),
  });
}

// ─── Memos ─────────────────────────────────────────────────────
export function useMemos(q?: string) {
  return useQuery<Memo[]>({
    queryKey: ["memos", q],
    queryFn: () => api.get("/memos", { params: q ? { q } : {} }).then((r) => r.data),
  });
}

export function useCreateMemo() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (data: Partial<MemoForm>) =>
      api.post("/memos", { memo: data }).then((r) => r.data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ["memos"] });
      invalidateDashboardQuery(qc);
    },
  });
}

export function useUpdateMemo() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ id, data }: { id: number; data: Partial<MemoForm> }) =>
      api.put(`/memos/${id}`, { memo: data }).then((r) => r.data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ["memos"] });
      invalidateDashboardQuery(qc);
    },
  });
}

export function useDeleteMemo() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (id: number) => api.delete(`/memos/${id}`),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ["memos"] });
      invalidateDashboardQuery(qc);
    },
  });
}

// ─── Files ─────────────────────────────────────────────────────
export function useFiles() {
  return useQuery<FileItem[]>({
    queryKey: ["files"],
    queryFn: () => api.get("/files").then((r) => r.data),
  });
}

export function useUploadFile() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (file: File) => {
      if (DIRECT_S3_UPLOAD_ENABLED) {
        const { data: upload } = await api
          .post<DirectUploadSession>("/files/direct_upload", {
            filename: file.name,
            byte_size: String(file.size),
          });
        const form = new FormData();
        Object.entries(upload.upload_fields).forEach(([key, value]) => form.append(key, value));
        form.append("file", file);
        await axios.post(upload.upload_url, form, { withCredentials: false });

        const { data } = await api.post<FileItem>("/files/complete", {
          key: upload.key,
          original_name: upload.original_name,
        });
        return data;
      }

      const fd = new FormData();
      fd.append("file[file]", file);
      return api.post("/files", fd, { headers: { "Content-Type": "multipart/form-data" } }).then((r) => r.data);
    },
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ["files"] });
      invalidateDashboardQuery(qc);
    },
  });
}

export function useDownloadFile() {
  return useMutation({
    mutationFn: (id: number) =>
      api.get<{ url: string }>(`/files/${id}/download`).then((response) => response.data),
  });
}

export function useDeleteFile() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (id: number) => api.delete(`/files/${id}`),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ["files"] });
      invalidateDashboardQuery(qc);
    },
  });
}

// ─── Settings / Account ────────────────────────────────────────
export function useUpdateProfile() {
  return useMutation({
    mutationFn: (data: ProfileForm) =>
      api.patch<UserResponse>("/me", { user: data }).then((r) => r.data),
  });
}

export function useUpdatePassword() {
  return useMutation({
    mutationFn: (data: PasswordForm) =>
      api.patch<MessageResponse>("/me/password", { user: data }).then((r) => r.data),
  });
}

export function useResetRecords() {
  const qc = useQueryClient();

  return useMutation({
    mutationFn: (feature: RecordResetFeature) =>
      api.delete<MessageResponse>(`/records/${feature}`).then((r) => r.data),
    onSuccess: (_, feature) => {
      if (feature === "assets") {
        invalidateAssetQueries(qc);
      }

      if (feature === "memos") {
        qc.invalidateQueries({ queryKey: ["memos"] });
        invalidateDashboardQuery(qc);
      }

      if (feature === "files") {
        qc.invalidateQueries({ queryKey: ["files"] });
        invalidateDashboardQuery(qc);
      }
    },
  });
}

// ─── Admin ─────────────────────────────────────────────────────
export function useAdminOverview() {
  return useQuery<AdminOverview>({
    queryKey: ["admin", "overview"],
    queryFn: () => api.get("/admin/overview").then((response) => response.data),
  });
}

export function useAdminUsers(query: string, page: number) {
  return useQuery<AdminUserPage>({
    queryKey: ["admin", "users", query, page],
    queryFn: () =>
      api.get("/admin/users", { params: { q: query, page } }).then((response) => response.data),
    refetchInterval: 30_000,
  });
}

export function useAdminUser(id: number) {
  return useQuery<AdminUser>({
    queryKey: ["admin", "users", id],
    queryFn: () => api.get(`/admin/users/${id}`).then((response) => response.data),
    enabled: Number.isInteger(id) && id > 0,
  });
}

function invalidateAdminData(qc: ReturnType<typeof useQueryClient>) {
  qc.invalidateQueries({ queryKey: ["admin", "overview"] });
  qc.invalidateQueries({ queryKey: ["admin", "users"] });
  qc.invalidateQueries({ queryKey: ["admin", "user_operation_logs"] });
}

export function useAdminSuspendUser() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (id: number) =>
      api.post<MessageResponse & { data: AdminUser }>(`/admin/users/${id}/suspend`).then((r) => r.data),
    onSuccess: () => invalidateAdminData(qc),
  });
}

export function useAdminReactivateUser() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (id: number) =>
      api.post<MessageResponse & { data: AdminUser }>(`/admin/users/${id}/reactivate`).then((r) => r.data),
    onSuccess: () => invalidateAdminData(qc),
  });
}

export function useAdminUpdateUserRole() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ id, role }: { id: number; role: UserRole }) =>
      api.patch<MessageResponse & { data: AdminUser }>(`/admin/users/${id}/role`, { user: { role } }).then((r) => r.data),
    onSuccess: () => invalidateAdminData(qc),
  });
}

export function useAdminDeleteUser() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: (id: number) => api.delete<MessageResponse>(`/admin/users/${id}`).then((r) => r.data),
    onSuccess: () => invalidateAdminData(qc),
  });
}

export function useAdminUserOperationLogs(page: number) {
  return useQuery<UserOperationLogPage>({
    queryKey: ["admin", "user_operation_logs", page],
    queryFn: () =>
      api.get("/admin/user_operation_logs", { params: { page } }).then((response) => response.data),
  });
}

export function useAdminAccessCounts(days = 30) {
  return useQuery<AdminAccessCounts>({
    queryKey: ["admin", "access_counts", days],
    queryFn: () =>
      api.get("/admin/access_counts", { params: { days } }).then((response) => response.data),
  });
}

export function useAdminVisitors(date: string) {
  return useQuery<AdminVisitors>({
    queryKey: ["admin", "visitors", date],
    queryFn: () =>
      api.get("/admin/visitors", { params: { date } }).then((response) => response.data),
  });
}
