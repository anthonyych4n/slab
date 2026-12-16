import { defineConfig } from "@playwright/test";

const path = new URL(process.env.NEXT_PUBLIC_SITE_URL || "http://localhost:3000").pathname.replace(/\/$/, "");
const baseURL = `http://127.0.0.1:4173${path}/`;

export default defineConfig({
  testDir: "./tests",
  forbidOnly: !!process.env.CI,
  retries: 0,
  use: { baseURL, reducedMotion: "reduce", trace: "retain-on-failure" },
  webServer: { command: "npm start -- 4173", url: baseURL, stderr: "ignore" },
  projects: [
    { name: "preview", testMatch: "preview.spec.ts" },
    { name: "desktop", testIgnore: "preview.spec.ts", use: { viewport: { width: 1440, height: 1000 } } },
    { name: "mobile", testIgnore: "preview.spec.ts", use: { viewport: { width: 375, height: 812 }, hasTouch: true, colorScheme: "dark" } },
  ],
});
