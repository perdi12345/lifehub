import axios from "axios";
import type { InternalAxiosRequestConfig } from "axios";
import { buildLoginRedirectPath, isPublicRoute } from "@/lib/auth";
import { useAuthStore } from "@/stores/authStore";

declare module "axios" {
  interface AxiosRequestConfig<D = any> {
    skipAuthRedirect?: boolean;
    lifehubRequestTracked?: boolean;
    lifehubAuthToken?: string | null;
  }

  interface InternalAxiosRequestConfig<D = any> {
    skipAuthRedirect?: boolean;
    lifehubRequestTracked?: boolean;
    lifehubAuthToken?: string | null;
  }
}

let activeApiRequestCount = 0;
const apiRequestListeners = new Set<() => void>();

export function subscribeToApiRequestCount(listener: () => void) {
  apiRequestListeners.add(listener);
  return () => apiRequestListeners.delete(listener);
}

export function getApiRequestCount() {
  return activeApiRequestCount;
}

function notifyApiRequestListeners() {
  apiRequestListeners.forEach((listener) => listener());
}

function startTrackingApiRequest(config: InternalAxiosRequestConfig) {
  if (config.lifehubRequestTracked) return;

  config.lifehubRequestTracked = true;
  activeApiRequestCount += 1;
  notifyApiRequestListeners();
}

function finishTrackingApiRequest(config?: InternalAxiosRequestConfig) {
  if (!config?.lifehubRequestTracked) return;

  config.lifehubRequestTracked = false;
  activeApiRequestCount = Math.max(0, activeApiRequestCount - 1);
  notifyApiRequestListeners();
}

function buildApiBaseUrl() {
  const configuredOrigin = process.env.NEXT_PUBLIC_API_URL?.replace(/\/+$/, "");

  if (!configuredOrigin) {
    return "/api/v1";
  }

  // `/api` と絶対 URL のどちらを渡しても `/api/v1` に正規化する。
  if (configuredOrigin.endsWith("/api")) {
    return `${configuredOrigin}/v1`;
  }

  return `${configuredOrigin}/api/v1`;
}

const API_BASE_URL = buildApiBaseUrl();
let isRedirectingForUnauthorized = false;

function localizeApiMessage(message: string) {
  const normalized = message.trim().replace(/\.$/, "");
  const exact: Record<string, string> = {
    "Invalid Email or password": "メールアドレスまたはパスワードが正しくありません",
    "Email has already been taken": "このメールアドレスは既に登録されています",
    "Email can't be blank": "メールアドレスを入力してください",
    "Email is invalid": "メールアドレスの形式が正しくありません",
    "Password can't be blank": "パスワードを入力してください",
    "Password confirmation doesn't match Password": "パスワードが一致しません",
    "Name can't be blank": "名前を入力してください",
  };

  if (exact[normalized]) return exact[normalized];

  const shortPassword = normalized.match(/^Password is too short \(minimum is (\d+) characters?\)$/i);
  if (shortPassword) return `パスワードは${shortPassword[1]}文字以上で入力してください`;

  return message;
}

const api = axios.create({
  baseURL: API_BASE_URL,
  headers: { "Content-Type": "application/json" },
  withCredentials: false,
});

// リクエストインターセプター（JWT トークンをヘッダーに付加）
api.interceptors.request.use((config) => {
  const token = useAuthStore.getState().token;
  config.lifehubAuthToken = token;
  if (token) config.headers.Authorization = `Bearer ${token}`;
  startTrackingApiRequest(config);
  return config;
});

// レスポンスインターセプター（401 時にログインページへリダイレクト）
api.interceptors.response.use(
  (res) => {
    finishTrackingApiRequest(res.config);
    return res;
  },
  (error) => {
    const config = error.config as InternalAxiosRequestConfig | undefined;
    finishTrackingApiRequest(config);

    if (
      error.response?.status === 401 &&
      typeof window !== "undefined" &&
      !config?.skipAuthRedirect
    ) {
      if (config?.lifehubAuthToken !== useAuthStore.getState().token) {
        return Promise.reject(error);
      }

      useAuthStore.getState().clearSession();

      if (!isPublicRoute(window.location.pathname) && !isRedirectingForUnauthorized) {
        isRedirectingForUnauthorized = true;
        window.location.assign(
          buildLoginRedirectPath(window.location.pathname, window.location.search)
        );
      }
    }

    return Promise.reject(error);
  }
);

export function getApiErrorMessage(error: unknown, fallback = "保存に失敗しました") {
  if (axios.isAxiosError(error)) {
    if (!error.response) {
      return "サーバーに接続できません。通信環境を確認して、もう一度お試しください。";
    }

    if (error.response?.status === 502 || error.response?.status === 504) {
      return "データベースを再開中の可能性があります。少し待ってから再試行してください。";
    }

    const data = error.response?.data;

    if (typeof data?.error === "string") {
      return localizeApiMessage(data.error);
    }

    if (Array.isArray(data?.errors) && data.errors.length > 0) {
      return data.errors.map((message: unknown) => localizeApiMessage(String(message))).join("、");
    }

    if (typeof data?.message === "string") {
      return localizeApiMessage(data.message);
    }

    return fallback;
  }

  return fallback;
}

export default api;
