"use client";

import { useRef, useState } from "react";
import { Upload, FileText, Image, File, Trash2, Download, FolderOpen } from "lucide-react";
import { useFiles, useUploadFile, useDeleteFile, useDownloadFile } from "@/hooks/useApi";
import { useActivityLogStore } from "@/stores/activityLogStore";
import { getApiErrorMessage } from "@/lib/api";
import {
  DIRECT_S3_UPLOAD_ENABLED,
  DIRECT_UPLOAD_ACCEPT,
  MAX_FILE_UPLOAD_BYTES,
  MAX_USER_FILE_BYTES,
} from "@/lib/fileUpload";
import type { FileItem } from "@/types";

function FileIcon({ type }: { type: string }) {
  if (type.startsWith("image/")) return <Image size={20} className="text-purple-500" />;
  if (type.includes("pdf"))       return <FileText size={20} className="text-red-500" />;
  return <File size={20} className="text-brand-500" />;
}

function formatBytes(bytes: number) {
  if (bytes >= 1024 * 1024 * 1024) return `${(bytes / (1024 * 1024 * 1024)).toFixed(1)} GB`;
  if (bytes < 1024)        return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export default function FilesPage() {
  const { data: files = [], error, isFetching, isLoading, refetch } = useFiles();
  const uploadMutation = useUploadFile();
  const deleteMutation = useDeleteFile();
  const downloadMutation = useDownloadFile();
  const addActivity = useActivityLogStore((state) => state.addItem);
  const [dragOver, setDragOver] = useState(false);
  const [uploadError, setUploadError] = useState<string | null>(null);
  const inputRef = useRef<HTMLInputElement>(null);
  const totalBytes = files.reduce((total, file) => total + file.byte_size, 0);

  const handleFiles = async (fileList: FileList | File[]) => {
    setUploadError(null);
    let usedBytes = totalBytes;

    for (const file of Array.from(fileList)) {
      if (file.size > MAX_FILE_UPLOAD_BYTES) {
        setUploadError("ファイルは1GB以下にしてください");
        continue;
      }
      if (usedBytes + file.size > MAX_USER_FILE_BYTES) {
        setUploadError("保存容量の合計は1GBまでです。不要なファイルを削除してからお試しください");
        continue;
      }

      try {
        await uploadMutation.mutateAsync(file);
        usedBytes += file.size;
        addActivity(`「${file.name}」をアップロードしました`);
      } catch (error) {
        setUploadError(getApiErrorMessage(error, `「${file.name}」をアップロードできませんでした`));
      }
    }
  };

  const handleDownload = (fileId: number) => {
    const tab = window.open("about:blank", "_blank");
    if (!tab) return;
    tab.opener = null;

    downloadMutation.mutate(fileId, {
      onSuccess: ({ url }) => tab.location.assign(url),
      onError: () => tab.close(),
    });
  };

  return (
    <div className="space-y-5 sm:space-y-6">
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-xl font-display font-bold text-slate-900 dark:text-slate-50 sm:text-2xl">ファイル管理</h1>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            {files.length} 件 · {formatBytes(totalBytes)} / 1 GB
          </p>
        </div>
        <button onClick={() => inputRef.current?.click()}
          disabled={uploadMutation.isPending} className="btn-primary w-full justify-center sm:w-auto">
          <Upload size={16} />
          {uploadMutation.isPending ? "アップロード中..." : "アップロード"}
        </button>
        <input ref={inputRef} type="file" multiple className="hidden"
          accept={DIRECT_S3_UPLOAD_ENABLED ? DIRECT_UPLOAD_ACCEPT : undefined}
          onChange={(e) => {
            if (e.target.files) void handleFiles(e.target.files);
            e.target.value = "";
          }} />
      </div>

      {error && (
        <div role="alert" className="rounded-xl border border-amber-200 bg-amber-50 p-3 text-sm text-amber-900 dark:border-amber-900 dark:bg-amber-950/40 dark:text-amber-100">
          <p>{getApiErrorMessage(error, "ファイル一覧を読み込めませんでした。")}</p>
          <button className="mt-2 underline" disabled={isFetching} onClick={() => void refetch()}>
            {isFetching ? "再試行中..." : "再試行"}
          </button>
        </div>
      )}

      {uploadError && (
        <p role="alert" className="rounded-xl bg-red-50 px-4 py-3 text-sm text-red-700 dark:bg-red-500/10 dark:text-red-300">
          {uploadError}
        </p>
      )}

      <div
        onDragOver={(e) => { e.preventDefault(); setDragOver(true); }}
        onDragLeave={() => setDragOver(false)}
        onDrop={(e) => { e.preventDefault(); setDragOver(false); void handleFiles(e.dataTransfer.files); }}
        onClick={() => inputRef.current?.click()}
        className={`cursor-pointer rounded-2xl border-2 border-dashed p-6 text-center transition-colors sm:p-10
          ${dragOver ? "border-brand-400 bg-brand-50 dark:bg-brand-500/10" : "border-slate-200 hover:border-brand-300 hover:bg-slate-50 dark:border-slate-700 dark:hover:bg-slate-900"}`}
      >
        <FolderOpen size={32} className={`mx-auto mb-3 ${dragOver ? "text-brand-500" : "text-slate-300 dark:text-slate-600"}`} />
        <p className="text-sm text-slate-500 dark:text-slate-400">ドラッグ＆ドロップ、またはクリックして選択</p>
        <p className="mt-1 text-xs text-slate-400 dark:text-slate-500">
          最大 1 GB / ファイル・合計 1 GBまで
          {DIRECT_S3_UPLOAD_ENABLED && "・PDF、画像、CSV、テキスト、Office文書"}
        </p>
      </div>

      {isLoading ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3 2xl:grid-cols-4">
          {Array.from({ length: 6 }).map((_, i) => <div key={i} className="card h-24 animate-pulse" />)}
        </div>
      ) : files.length === 0 ? (
        <p className="py-8 text-center text-sm text-slate-400 dark:text-slate-500">ファイルがありません</p>
      ) : (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3 2xl:grid-cols-4">
          {files.map((f: FileItem) => (
            <div key={f.id} className="card hover:shadow-card-hover transition-shadow group">
              <div className="flex items-start gap-3">
                <div className="rounded-xl bg-slate-50 p-2 dark:bg-slate-800">
                  <FileIcon type={f.content_type} />
                </div>
                <div className="flex-1 min-w-0">
                  <p className="truncate text-sm font-medium text-slate-800 dark:text-slate-100">{f.original_name}</p>
                  <p className="mt-0.5 text-xs text-slate-400 dark:text-slate-500">{formatBytes(f.byte_size)}</p>
                  <p className="mt-0.5 text-xs text-slate-300 dark:text-slate-600">
                    {new Date(f.created_at).toLocaleDateString("ja-JP")}
                  </p>
                </div>
              </div>
              <div className="mt-3 flex gap-2 opacity-100 transition-opacity sm:opacity-0 sm:group-hover:opacity-100">
                <button type="button" onClick={() => handleDownload(f.id)}
                  className="btn-ghost py-1 text-xs flex-1 justify-center">
                  <Download size={12} /> 開く
                </button>
                <button onClick={() => {
                  if (!window.confirm(`「${f.original_name}」を削除しますか？`)) return;
                  deleteMutation.mutate(f.id, {
                    onSuccess: () => addActivity(`「${f.original_name}」を削除しました`),
                  });
                }}
                  disabled={deleteMutation.isPending}
                  className="btn-ghost py-1 text-xs text-red-500 hover:bg-red-50 dark:hover:bg-red-500/10">
                  <Trash2 size={12} />
                </button>
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
