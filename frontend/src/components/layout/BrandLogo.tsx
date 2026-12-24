import { useId } from "react";

interface BrandLogoProps {
  size?: "sm" | "md" | "lg";
  tone?: "adaptive" | "light";
  className?: string;
}

const logoSizes = {
  sm: { mark: "size-6", text: "text-sm" },
  md: { mark: "size-8", text: "text-lg" },
  lg: { mark: "size-10", text: "text-3xl" },
} as const;

export default function BrandLogo({ size = "md", tone = "adaptive", className = "" }: BrandLogoProps) {
  const dimensions = logoSizes[size];
  const wordmarkColor = tone === "light" ? "text-slate-900" : "text-slate-900 dark:text-slate-100";
  const accentColor = tone === "light" ? "text-brand-600" : "text-brand-600 dark:text-brand-300";
  const gradientId = useId().replace(/:/g, "");
  const blueGradientId = `${gradientId}-blue`;
  const discGradientId = `${gradientId}-disc`;

  return (
    <span
      className={`inline-flex shrink-0 items-center gap-2.5 ${className}`}
      role="img"
      aria-label="LifeHub"
    >
      <svg
        className={`${dimensions.mark} shrink-0`}
        viewBox="0 0 48 48"
        fill="none"
        aria-hidden="true"
      >
        <defs>
          <linearGradient id={blueGradientId} x1="12" y1="11" x2="36" y2="36" gradientUnits="userSpaceOnUse">
            <stop stopColor="#60A5FA" />
            <stop offset="1" stopColor="#2563EB" />
          </linearGradient>
          <radialGradient id={discGradientId} cx="0" cy="0" r="1" gradientTransform="translate(18 11) rotate(67) scale(37)" gradientUnits="userSpaceOnUse">
            <stop stopColor="#101D2A" />
            <stop offset="1" stopColor="#050B12" />
          </radialGradient>
        </defs>
        <circle cx="24" cy="24" r="23" fill={`url(#${discGradientId})`} />
        <circle cx="24" cy="24" r="22.65" stroke="#1E293B" strokeOpacity=".55" strokeWidth=".7" />
        <path
          fill={`url(#${blueGradientId})`}
          d="M12.4 12.2h4.25v17.6h6.1l5.1-4.7v5.45l-3.1 2.85H12.55a1.5 1.5 0 0 1-1.5-1.5V13.7a1.5 1.5 0 0 1 1.35-1.5Z"
        />
        <rect x="22.7" y="18.6" width="4.1" height="14.9" fill={`url(#${blueGradientId})`} />
        <rect x="22.7" y="18.6" width="12.5" height="4.3" fill={`url(#${blueGradientId})`} />
        <path fill={`url(#${blueGradientId})`} d="M31.1 12.2h2.6a1.5 1.5 0 0 1 1.5 1.5v18.3a1.5 1.5 0 0 1-1.5 1.5h-2.6a1.5 1.5 0 0 1-1.5-1.5V13.7a1.5 1.5 0 0 1 1.5-1.5Z" />
      </svg>
      <span className={`font-display font-bold tracking-tight ${wordmarkColor} ${dimensions.text}`}>
        L<span className={accentColor}>i</span>feHub
      </span>
    </span>
  );
}
