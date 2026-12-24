import { defineConfig } from "vitest/config";

export default defineConfig({
  preview: { proxy: { "/api": "http://127.0.0.1:8000" } },
  test: { include: ["src/**/*.test.ts"] },
});
