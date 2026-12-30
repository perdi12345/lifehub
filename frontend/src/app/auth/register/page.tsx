"use client";

import { useEffect, useState } from "react";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { useRouter, useSearchParams } from "next/navigation";
import Link from "next/link";
import { Eye, EyeOff, LockKeyhole, UserRound } from "lucide-react";
import api, { getApiErrorMessage } from "@/lib/api";
import { extractBearerToken, getPostAuthRedirectPath, IS_REGISTRATION_ENABLED } from "@/lib/auth";
import { useAuthStore } from "@/stores/authStore";
import type { AuthResponse } from "@/types";
import BrandLogo from "@/components/layout/BrandLogo";

const schema = z.object({
  name: z.string().trim().min(1, "お名前を入力してください").max(80, "お名前は80文字以内で入力してください"),
  email: z.string().trim().email("メールアドレスの形式が正しくありません"),
  password: z.string().min(6, "パスワードは6文字以上で入力してください"),
  password_confirmation: z.string().min(1, "確認のため、もう一度入力してください"),
}).refine((d) => d.password === d.password_confirmation, {
  message: "パスワードが一致しません",
  path: ["password_confirmation"],
});
type Form = z.infer<typeof schema>;

export default function RegisterPage() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const setSession = useAuthStore((s) => s.setSession);
  const clearSession = useAuthStore((s) => s.clearSession);
  const hasHydrated = useAuthStore((s) => s.hasHydrated);
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirmation, setShowConfirmation] = useState(false);
  const { register, handleSubmit, setError, formState: { errors, isSubmitting } } = useForm<Form>({
    resolver: zodResolver(schema),
    mode: "onBlur",
  });

  useEffect(() => {
    if (hasHydrated) clearSession();
  }, [clearSession, hasHydrated]);

  if (!IS_REGISTRATION_ENABLED) {
    return (
      <div className="auth-page flex min-h-screen items-center justify-center px-4 py-8 sm:p-6">
        <div className="card w-full max-w-md text-center">
          <span className="mx-auto inline-flex h-12 w-12 items-center justify-center rounded-2xl bg-slate-100 text-slate-600 dark:bg-slate-800 dark:text-slate-300">
            <LockKeyhole size={22} aria-hidden="true" />
          </span>
          <h1 className="mt-4 font-display text-2xl font-bold text-slate-900 dark:text-slate-100">新規登録は停止中です</h1>
          <p className="mt-3 text-sm leading-6 text-slate-500 dark:text-slate-400">現在、アカウントの新規作成を受け付けていません。利用については管理者にお問い合わせください。</p>
          <Link href="/auth/login" className="btn-primary mt-6 justify-center">ログインへ戻る</Link>
        </div>
      </div>
    );
  }

  const onSubmit = async (data: Form) => {
    clearSession();

    try {
      const r = await api.post<AuthResponse>(
        "/auth",
        { user: data },
        { skipAuthRedirect: true }
      );
      const token = extractBearerToken(r.headers["authorization"]);

      if (!token) {
        throw new Error("認証トークンを取得できませんでした");
      }

      setSession(r.data.data, token);
      router.replace(getPostAuthRedirectPath(searchParams.get("next")));
    } catch (error) {
      setError("root", {
        message: getApiErrorMessage(
          error,
          "登録に失敗しました。入力内容を確認して、もう一度お試しください。"
        ),
      });
    }
  };

  const inputClass = (invalid: boolean) => `input ${invalid ? "border-red-400 focus:border-red-500 focus:ring-red-400/20" : ""}`;

  return (
    <main className="auth-page flex min-h-screen items-center justify-center px-4 py-8 sm:px-6 sm:py-12">
      <div className="w-full max-w-md">
        <header className="mb-6 text-center sm:mb-8">
          <Link href="/" aria-label="LifeHub ホーム"><BrandLogo size="lg" tone="light" /></Link>
          <p className="mt-3 text-sm text-slate-600 dark:text-slate-300">毎日の記録を、ひとつの場所に。</p>
        </header>

        <section className="card p-5 sm:p-8" aria-labelledby="register-title">
          <div className="mb-6">
            <p className="text-xs font-semibold tracking-wide text-brand-700 dark:text-brand-300">アカウント登録</p>
            <h1 id="register-title" className="mt-1 font-display text-2xl font-bold text-slate-900 dark:text-slate-100">LifeHubをはじめる</h1>
            <p className="mt-2 text-sm leading-6 text-slate-500 dark:text-slate-400">お名前とメールアドレスを登録すると、すぐにご利用いただけます。</p>
          </div>

          <form onSubmit={handleSubmit(onSubmit)} noValidate className="space-y-4">
            {errors.root && (
              <p role="alert" className="rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm leading-5 text-red-700 dark:border-red-900/60 dark:bg-red-500/10 dark:text-red-300">{errors.root.message}</p>
            )}

            <div>
              <label className="label" htmlFor="register-name">お名前</label>
              <div className="relative">
                <UserRound size={17} className="pointer-events-none absolute left-3.5 top-1/2 -translate-y-1/2 text-slate-400" aria-hidden="true" />
                <input id="register-name" className={`${inputClass(Boolean(errors.name))} pl-10`} autoComplete="name" autoCapitalize="words" maxLength={80} placeholder="山田 太郎" aria-invalid={Boolean(errors.name)} aria-describedby={errors.name ? "register-name-error" : undefined} {...register("name")} />
              </div>
              {errors.name && <p id="register-name-error" className="mt-1.5 text-xs text-red-600 dark:text-red-300">{errors.name.message}</p>}
            </div>

            <div>
              <label className="label" htmlFor="register-email">メールアドレス</label>
              <input id="register-email" className={inputClass(Boolean(errors.email))} type="email" inputMode="email" autoComplete="email" autoCapitalize="none" spellCheck={false} placeholder="you@example.com" aria-invalid={Boolean(errors.email)} aria-describedby={errors.email ? "register-email-error" : undefined} {...register("email")} />
              {errors.email && <p id="register-email-error" className="mt-1.5 text-xs text-red-600 dark:text-red-300">{errors.email.message}</p>}
            </div>

            <div>
              <label className="label" htmlFor="register-password">パスワード</label>
              <div className="relative">
                <input id="register-password" className={`${inputClass(Boolean(errors.password))} pr-12`} type={showPassword ? "text" : "password"} autoComplete="new-password" minLength={6} aria-invalid={Boolean(errors.password)} aria-describedby={errors.password ? "register-password-error register-password-hint" : "register-password-hint"} {...register("password")} />
                <button type="button" className="absolute inset-y-0 right-0 inline-flex w-11 items-center justify-center text-slate-500 hover:text-slate-800 dark:text-slate-400 dark:hover:text-slate-100" onClick={() => setShowPassword((shown) => !shown)} aria-label={showPassword ? "パスワードを隠す" : "パスワードを表示"} aria-pressed={showPassword}>
                  {showPassword ? <EyeOff size={18} aria-hidden="true" /> : <Eye size={18} aria-hidden="true" />}
                </button>
              </div>
              {errors.password && <p id="register-password-error" className="mt-1.5 text-xs text-red-600 dark:text-red-300">{errors.password.message}</p>}
              <p id="register-password-hint" className="mt-1.5 text-xs text-slate-500 dark:text-slate-400">6文字以上。推測されにくいパスワードを設定してください。</p>
            </div>

            <div>
              <label className="label" htmlFor="register-password-confirmation">パスワード（確認）</label>
              <div className="relative">
                <input id="register-password-confirmation" className={`${inputClass(Boolean(errors.password_confirmation))} pr-12`} type={showConfirmation ? "text" : "password"} autoComplete="new-password" aria-invalid={Boolean(errors.password_confirmation)} aria-describedby={errors.password_confirmation ? "register-confirmation-error" : undefined} {...register("password_confirmation")} />
                <button type="button" className="absolute inset-y-0 right-0 inline-flex w-11 items-center justify-center text-slate-500 hover:text-slate-800 dark:text-slate-400 dark:hover:text-slate-100" onClick={() => setShowConfirmation((shown) => !shown)} aria-label={showConfirmation ? "確認用パスワードを隠す" : "確認用パスワードを表示"} aria-pressed={showConfirmation}>
                  {showConfirmation ? <EyeOff size={18} aria-hidden="true" /> : <Eye size={18} aria-hidden="true" />}
                </button>
              </div>
              {errors.password_confirmation && <p id="register-confirmation-error" className="mt-1.5 text-xs text-red-600 dark:text-red-300">{errors.password_confirmation.message}</p>}
            </div>

            <button type="submit" disabled={isSubmitting} className="btn-primary mt-2 w-full justify-center disabled:cursor-not-allowed disabled:opacity-60">
              {isSubmitting ? "アカウントを作成しています…" : "無料でアカウントを作成"}
            </button>
            <p className="text-center text-xs leading-5 text-slate-500 dark:text-slate-400">入力内容はアカウント作成とログインに使用します。</p>
          </form>

          <div className="mt-6 border-t border-slate-100 pt-5 text-center dark:border-slate-800">
            <p className="text-sm text-slate-600 dark:text-slate-300">
              すでにアカウントをお持ちですか？{" "}
              <Link href="/auth/login" className="font-semibold text-brand-700 underline decoration-brand-300 underline-offset-4 hover:text-brand-800 dark:text-brand-300 dark:hover:text-brand-200">ログイン</Link>
            </p>
          </div>
        </section>
        <p className="mt-5 text-center text-xs text-slate-500 dark:text-slate-400">お困りの場合は、管理者までお問い合わせください。</p>
      </div>
    </main>
  );
}
