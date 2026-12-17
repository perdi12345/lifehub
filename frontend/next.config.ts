import type { NextConfig } from "next";

const staticExport = process.env.STATIC_EXPORT === "true";

const nextConfig: NextConfig = staticExport
  ? {
      output: "export",
      trailingSlash: true,
    }
  : {
      output: "standalone",
      async rewrites() {
        const apiOrigin = process.env.NEXT_PUBLIC_API_URL?.replace(/\/+$/, "") ?? "http://backend:3001";

        if (apiOrigin.startsWith("/")) {
          return [];
        }

        return [
          {
            source: "/api/v1/:path*",
            destination: `${apiOrigin}/api/v1/:path*`,
          },
        ];
      },
    };

export default nextConfig;
