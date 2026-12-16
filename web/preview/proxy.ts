import { createHash, createHmac, timingSafeEqual } from "node:crypto";
import { NextRequest, NextResponse } from "next/server";

const cookie = "__Host-slab-preview";
const lifetime = 24 * 60 * 60;
const headers = { "Cache-Control": "private, no-store", "X-Robots-Tag": "noindex, nofollow" };

function matches(a: string, b: string) {
  const digest = (value: string) => createHash("sha256").update(value).digest();
  return timingSafeEqual(digest(a), digest(b));
}

function ticket(password: string, expires: number) {
  const signature = createHmac("sha256", password).update(`slab-preview:${expires}`).digest("base64url");
  return `${expires}.${signature}`;
}

// No matcher. Apply the same gate to pages, RSC requests and static assets.
export async function proxy(request: NextRequest) {
  const password = process.env.SLAB_PREVIEW_PASSWORD;
  if (!password) return new NextResponse("Preview unavailable", { status: 503, headers });

  const now = Math.floor(Date.now() / 1000);
  const value = request.cookies.get(cookie)?.value || "";
  const expires = Number(value.split(".")[0]);
  if (expires > now && matches(value, ticket(password, expires))) {
    return NextResponse.next({ headers });
  }

  const submitted = request.method === "POST";
  if (submitted && request.headers.get("content-type")?.startsWith("application/x-www-form-urlencoded")) {
    const form = await request.formData().catch(() => null);
    const input = form?.get("password");
    if (typeof input === "string" && matches(input, password)) {
      const path = request.nextUrl.pathname;
      const location = path === "/privacy/" || path === "/support/" ? path : "/";
      const response = NextResponse.redirect(new URL(location, request.url), { status: 303, headers });
      response.cookies.set(cookie, ticket(password, now + lifetime), {
        maxAge: lifetime, secure: true, httpOnly: true, sameSite: "lax", path: "/",
      });
      return response;
    }
  }
  return new NextResponse(gate(submitted), {
    status: 401,
    headers: {
      ...headers,
      "Content-Type": "text/html; charset=utf-8",
      "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

function gate(rejected: boolean) {
  return `<!doctype html>
<html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Private preview · Slab</title>
<style>
*{box-sizing:border-box}
body{margin:0;min-height:100svh;display:grid;place-items:center;padding:20px;color-scheme:light dark;
font:16px -apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif;letter-spacing:-.015em;color:light-dark(#1d1d1f,#f5f5f7);
background:radial-gradient(ellipse at 50% 25%,#007aff16,transparent 60%),light-dark(#f5f5f7,#101115)}
main{width:min(100%,376px);text-align:center;padding:38px 30px 32px;border:1px solid #8882;
border-radius:28px;box-shadow:0 20px 60px #002c6810;background:light-dark(white,#1c1d21)}
i{display:grid;grid-template-columns:58fr 42fr;gap:4px;margin:auto;width:60px;height:60px;padding:10px;
border-radius:16px;background:linear-gradient(#0781ff,#399dff);box-shadow:0 3px 16px #007aff38}
b{background:white;border-radius:6px}b:first-child{grid-row:span 2}b:nth-child(2){opacity:.78}b:last-child{opacity:.58}
h1{margin:21px 0 5px;font-size:28px;letter-spacing:-.04em}p{margin:0 0 26px;color:light-dark(#626267,#b0b1bd)}
input,button{width:100%;padding:13px 15px;border-radius:13px;font:inherit}
input{background:transparent;color:inherit;border:1px solid #8888}
:focus-visible{outline:3px solid #007aff55;outline-offset:2px}
button{margin-top:14px;cursor:pointer;border:0;background:#0071e3;color:white;font-weight:600}
button:hover{background:#0064ce}[role=alert]{margin:13px 0 0;font-size:14px;color:light-dark(#b52020,#ff8686)}
</style></head><body><main>
<i aria-hidden="true"><b></b><b></b><b></b></i>
<h1>Slab for Mac</h1><p>Private preview</p>
<form method="post">
<input aria-label="Preview password" type="password" name="password" placeholder="Preview password" required autocomplete="current-password" autofocus>
${rejected ? '<p role="alert">Incorrect password. Try again.</p>' : ""}
<button type="submit">Open preview</button>
</form></main></body></html>`;
}
