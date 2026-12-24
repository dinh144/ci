import { expect, test } from "@playwright/test";

test("shows the message from Postgres", async ({ page }) => {
  await page.goto("/");
  await expect(page.locator("#message")).toHaveText("hello from postgres");
});
