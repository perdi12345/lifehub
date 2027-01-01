// ========== User ==========
export interface User {
  id: number;
  email: string;
  name: string;
  role: UserRole;
  suspended_at: string | null;
  created_at: string;
}

export type UserRole = "member" | "admin" | "super_admin";

export interface AdminOverview {
  user_count: number;
  asset_item_count: number;
  asset_snapshot_count: number;
  transaction_count: number;
  memo_count: number;
  file_count: number;
  file_storage_bytes: number;
}

export interface AdminUser extends User {
  last_seen_at: string | null;
  online: boolean;
  asset_item_count?: number;
  asset_snapshot_count?: number;
  transaction_count?: number;
  memo_count?: number;
  file_count?: number;
  file_storage_bytes?: number;
}

export interface AdminUserPage {
  users: AdminUser[];
  meta: {
    page: number;
    per_page: number;
    total_count: number;
    total_pages: number;
  };
}

export interface UserOperationLog {
  id: number;
  user_id: number | null;
  user_email: string;
  http_method: string;
  endpoint: string;
  status: number;
  occurred_at: string;
}

export interface UserOperationLogPage {
  logs: UserOperationLog[];
  meta: {
    page: number;
    per_page: number;
    total_count: number;
    total_pages: number;
  };
}

export interface AccessCountRow {
  date: string;
  count: number;
}

export interface AccessEndpointCount {
  http_method: string;
  endpoint: string;
  count: number;
}

export interface AdminAccessCounts {
  days: number;
  total_count: number;
  by_day: AccessCountRow[];
  by_endpoint: AccessEndpointCount[];
}

export interface AdminVisitorRequest {
  http_method: string;
  endpoint: string;
  status: number;
  count: number;
}

export interface AdminVisitorAccount {
  user_id: number | null;
  user_email: string;
  user_name: string;
  request_count: number;
  requests: AdminVisitorRequest[];
}

export interface AdminVisitors {
  start_date: string;
  end_date: string;
  selected_date: string;
  today_visitor_count: number;
  total_visitor_days: number;
  by_day: AccessCountRow[];
  selected_day: {
    visitor_count: number;
    accounts: AdminVisitorAccount[];
  };
}

export interface AuthResponse {
  message: string;
  data: User;
  errors?: string[];
}

export interface MessageResponse {
  message: string;
}

export interface UserResponse extends MessageResponse {
  data: User;
}

// ========== Assets ==========
export interface AssetItem {
  id: number;
  name: string;
  description: string;
  created_at: string;
  updated_at: string;
}

export interface AssetForm {
  name: string;
  description?: string;
}

export interface AssetSnapshot {
  id: number;
  asset_item_id: number;
  amount: number | string;
  recorded_on: string;
  note?: string | null;
  created_at: string;
  updated_at: string;
}

export interface AssetSnapshotForm {
  asset_item_id: number;
  amount: number;
  recorded_on: string;
  note?: string;
}

export interface AssetSnapshotBatchForm {
  recorded_on: string;
  note?: string;
  items: Array<{
    asset_item_id: number;
    amount: number;
    note?: string;
  }>;
}

export interface DashboardData {
  assets: AssetItem[];
  asset_snapshots: AssetSnapshot[];
  memos: Memo[];
  file_count: number;
}

// ========== Legacy Money ==========
export type TransactionType = "income" | "expense";

export interface Transaction {
  id: number;
  title: string;
  amount: number;
  transaction_type: TransactionType;
  category: string;
  date: string;
  note?: string;
  created_at: string;
}

export interface TransactionForm {
  title: string;
  amount: number;
  transaction_type: TransactionType;
  category: string;
  date: string;
  note?: string;
}

// ========== Memos ==========
export type MemoType = "normal" | "deadline";

export interface Memo {
  id: number;
  title: string;
  content: string;
  tags: string[];
  pinned: boolean;
  memo_type: MemoType;
  deadline_at: string | null;
  created_at: string;
  updated_at: string;
}

export interface MemoForm {
  title: string;
  content: string;
  tags: string[];
  pinned: boolean;
  memo_type: MemoType;
  deadline_at?: string | null;
}

export interface ProfileForm {
  name: string;
}

export interface PasswordForm {
  current_password: string;
  password: string;
  password_confirmation: string;
}

export type RecordResetFeature = "assets" | "memos" | "files" | "transactions";

// ========== Files ==========
export interface FileItem {
  id: number;
  name: string;
  original_name: string;
  content_type: string;
  byte_size: number;
  url?: string | null;
  folder?: string;
  created_at: string;
}

export interface DirectUploadSession {
  upload_url: string;
  upload_fields: Record<string, string>;
  key: string;
  original_name: string;
  content_type: string;
}

// ========== API ==========
export interface ApiResponse<T> {
  data: T;
  meta?: {
    total: number;
    page: number;
    per_page: number;
  };
}

export interface ApiError {
  error: string;
  details?: Record<string, string[]>;
}
