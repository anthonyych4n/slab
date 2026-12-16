import type { NextConfig } from "next";

// Project Pages lives under /slab/. A custom domain and local dev use /.
const url = new URL(process.env.NEXT_PUBLIC_SITE_URL || "http://localhost:3000");
const nextConfig: NextConfig = {
  output: "export",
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
