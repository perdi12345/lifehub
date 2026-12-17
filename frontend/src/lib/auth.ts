export const DEFAULT_AUTHENTICATED_PATH = "/dashboard";
export const PUBLIC_AUTH_PATHS = ["/auth/login", "/auth/register"] as const;
export const IS_REGISTRATION_ENABLED =
  process.env.NODE_ENV !== "production" || process.env.NEXT_PUBLIC_ALLOW_REGISTRATION === "true";

export function isPublicPagePath(pathname: string) {
  return pathname === "/" || pathname === "/tutorial" || pathname.startsWith("/tutorial/");
}

export function isPublicAuthPath(pathname: string) {
  return PUBLIC_AUTH_PATHS.some((path) => pathname === path || pathname.startsWith(`${path}/`));
}

export function isPublicRoute(pathname: string) {
  return isPublicPagePath(pathname) || isPublicAuthPath(pathname);
}

export function sanitizeRedirectPath(pathname: string | null | undefined) {
  if (!pathname || !pathname.startsWith("/") || pathname.startsWith("//")) {
    return null;
  }

  const [pathnameOnly] = pathname.split("?");

  if (isPublicAuthPath(pathnameOnly)) {
    return null;
  }

  return pathname;
}

export function buildLoginRedirectPath(pathname: string, search = "") {
  const nextPath = sanitizeRedirectPath(`${pathname}${search}`);

  if (!nextPath) {
    return "/auth/login";
  }

  const params = new URLSearchParams({ next: nextPath });
  return `/auth/login?${params.toString()}`;
}

export function getPostAuthRedirectPath(nextPath: string | null | undefined) {
  return sanitizeRedirectPath(nextPath) ?? DEFAULT_AUTHENTICATED_PATH;
}

export function extractBearerToken(headerValue?: string | null) {
  if (!headerValue) {
    return null;
  }

  const token = headerValue.replace(/^Bearer\s+/i, "").trim();
  return token.length > 0 ? token : null;
}
