import type { NextConfig } from "next";
import { existsSync } from "node:fs";

// Next's static exporter cannot run Proxy. Only Vercel builds install it.
const preview = existsSync("src/proxy.ts");
if (process.env.VERCEL && !preview) throw new Error("Missing private preview proxy");
const domain = process.env.VERCEL_PROJECT_PRODUCTION_URL;
const url = new URL(preview && domain ? `https://${domain}` : process.env.NEXT_PUBLIC_SITE_URL || "http://localhost:3000");
const nextConfig: NextConfig = {
  output: preview ? undefined : "export",
  env: { NEXT_PUBLIC_SITE_URL: url.href },
  trailingSlash: true,
  basePath: url.pathname.replace(/\/$/, ""),
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
