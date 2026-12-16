import { expect, test, type Page } from "@playwright/test";

const publicURL = (process.env.NEXT_PUBLIC_SITE_URL || "http://localhost:3000").replace(/\/$/, "");
const releases = "https://github.com/anthonyych4n/slab/releases";

test("reduced motion hydrates the still desktop without replacing the page", async ({ page }) => {
  const errors: string[] = [];
  page.on("pageerror", (error) => errors.push(error.message));
  await page.goto("./");
  await expect(page.locator("#top").getByText("Main + 2", { exact: true })).toBeVisible();
  expect(errors).toEqual([]);
});

test("the install links match the available release", async ({ page }) => {
  await page.goto("./");
  if (process.env.NEXT_PUBLIC_HAS_DMG === "true") {
    const buttons = page.getByRole("link", { name: /^Download( for macOS)?$/ });
    await expect(buttons).toHaveCount(3);
    for (const button of await buttons.all()) {
      await expect(button).toHaveAttribute("href", `${releases}/latest/download/Slab.dmg`);
    }
  } else {
    await expect(page.locator('a[href*="/releases/latest"]')).toHaveCount(0);
    await page.getByRole("link", { name: "Build from source" }).click();
    await expect(page).toHaveURL(/\/#download$/);
    await expect(page.locator("#download pre")).toContainText("./scripts/run-local.sh");
    await expect(page.getByRole("link", { name: "Check GitHub Releases" })).toHaveAttribute("href", releases);
  }
  await expect(page.getByRole("link", { name: "Mac App Store" })).toHaveCount(0);
});

test("support, privacy and social links work under the deployed path", async ({ page, request, baseURL }) => {
  await page.goto("./");
  for (const [route, title] of [["", "Tile your Mac"], ["privacy/", "Privacy Policy"], ["support/", "Support"]]) {
    if (route) await page.getByRole("navigation", { name: "Footer" }).getByText(title.split(" ")[0]).click();
    await expect(page).toHaveURL(`${baseURL}${route}`);
    await expect(page.getByRole("heading", { level: 1 })).toContainText(title);
    await expect(page.locator('link[rel="canonical"]')).toHaveAttribute("href", `${publicURL}/${route}`);
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true);
  }
  await expect(page.locator('meta[property="og:image"]')).toHaveAttribute("content", `${publicURL}/social.png`);
  const image = await request.get("./social.png");
  expect(image.headers()["content-type"]).toBe("image/png");
  expect(await (await request.get("./sitemap.xml")).text()).toContain(`${publicURL}/privacy/`);
});

async function openDemo(page: Page) {
  await page.goto("./#try-it");
  const editor = page.getByRole("group", { name: /^Editor window/ });
  await expect(editor).toBeVisible();
  await editor.scrollIntoViewIfNeeded();
  return editor;
}

test("keyboard snaps, unsnap and reset preserve the desktop", async ({ page }) => {
  const editor = await openDemo(page);
  const status = page.locator("#try-it [aria-live]");
  const original = await editor.boundingBox();
  for (const [key, label] of [["ArrowLeft", "Left half"], ["ArrowRight", "Right half"], ["ArrowUp", "Top half"],
    ["ArrowDown", "Bottom half"], ["Enter", "Full screen"]]) {
    await editor.press(`Control+Alt+${key}`);
    await expect(status).toHaveText(`Editor snapped to ${label}.`);
    await expect(editor).toHaveAccessibleName("Editor window, snapped");
  }
  await editor.press("Control+Alt+KeyZ");
  await expect(status).toHaveText("Editor restored to its previous size.");
  await expect.poll(() => editor.boundingBox()).toEqual(original);
  await editor.press("Control+Alt+ArrowRight");
  await page.getByRole("button", { name: "Reset desktop" }).click();
  await expect(status).toHaveText("Desktop reset.");
  await expect(editor).toHaveAccessibleName("Editor window");
});

async function dragToEdge(page: Page) {
  const editor = await openDemo(page);
  const box = await editor.boundingBox();
  const desktop = await editor.locator("..").boundingBox();
  if (!box || !desktop) throw new Error("Missing demo window");
  await page.mouse.move(box.x + box.width / 2, box.y + 15);
  await page.mouse.down();
  await page.mouse.move(desktop.x + 1, desktop.y + desktop.height / 2, { steps: 8 });
  await page.mouse.up();
  await expect(editor).toHaveAccessibleName("Editor window, snapped");
  const assist = page.getByRole("dialog", { name: /Snap Assist:.*Right/ });
  await expect(assist.getByRole("button").first()).toBeFocused();
  return assist;
}

test("dragging to an edge offers the other windows and fills the empty half", async ({ page }) => {
  const assist = await dragToEdge(page);
  await expect(assist.getByRole("button")).toHaveCount(3);
  await assist.getByRole("button", { name: "Browser" }).click();
  await expect(assist).toHaveCount(0);
  await expect(page.getByRole("group", { name: "Browser window, snapped" })).toBeVisible();
});

test("Escape cancels Snap Assist without moving a second window", async ({ page }) => {
  const assist = await dragToEdge(page);
  await page.keyboard.press("Escape");
  await expect(assist).toHaveCount(0);
  await expect(page.getByRole("group", { name: /, snapped$/ })).toHaveCount(1);
});

test("assistant prompts arrange three windows and explain local permissions", async ({ page }) => {
  await page.goto("./#mcp");
  const section = page.locator("#mcp");
  const prompts = section.getByRole("group", { name: "Sample prompts" }).getByRole("button");
  const positions = async () => section.locator("[data-window]").evaluateAll((nodes) =>
    nodes.map((node) => Math.round(parseFloat((node as HTMLElement).style.left))));
  await expect.poll(positions).toEqual([0, 67, 67]);
  await expect(section.getByText("1 failed · checkout")).toBeVisible();
  await prompts.nth(1).click();
  await expect(section.getByText("Paused · click")).toBeVisible();
  await expect(section.getByRole("button", { name: "Copy prompt" })).toBeVisible();
  await expect.poll(positions).toEqual([33, 67, 0]);
  await prompts.nth(2).click();
  await expect(section.getByText("Order confirmed")).toBeVisible();
  await expect.poll(positions).toEqual([0, 33, 0]);
  await expect(section.getByRole("status")).toContainText("2 + Main");
  await section.locator("summary").click();
  await expect(section.getByText(/Access is off by default/)).toBeVisible();
});
