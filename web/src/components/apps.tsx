/**
 * Made-up apps for the mock desktops. Generic names and our own icons, so the
 * demo never looks like it is endorsing (or impersonating) a real app.
 */
export type AppKind = "editor" | "browser" | "terminal" | "inbox";

export type MockApp = { id: AppKind; name: string; tint: [string, string] };

export const APPS: Record<AppKind, MockApp> = {
  editor: { id: "editor", name: "Editor", tint: ["#7b7af0", "#5856d6"] },
  browser: { id: "browser", name: "Browser", tint: ["#4cc3d9", "#1f9bb5"] },
  terminal: { id: "terminal", name: "Terminal", tint: ["#56565c", "#2c2c30"] },
  inbox: { id: "inbox", name: "Inbox", tint: ["#ffb340", "#f08a00"] },
};

export function AppIcon({ app, size = 16 }: { app: MockApp; size?: number }) {
  return (
    <span
      aria-hidden
      className="inline-flex shrink-0 items-center justify-center text-white"
      style={{
        width: size,
        height: size,
        borderRadius: size * 0.26,
        background: `linear-gradient(to bottom, ${app.tint[0]}, ${app.tint[1]})`,
        boxShadow: "inset 0 0 0 0.5px rgb(255 255 255 / 0.25), 0 0.5px 1px rgb(0 0 0 / 0.2)",
      }}
    >
      <svg viewBox="0 0 16 16" width={size * 0.62} height={size * 0.62} fill="none" stroke="currentColor" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round">
        {app.id === "editor" && <path d="M5.5 4.5 2 8l3.5 3.5M10.5 4.5 14 8l-3.5 3.5" />}
        {app.id === "browser" && (
          <>
            <circle cx="8" cy="8" r="6" />
            <path d="m10.5 5.5-1.6 3.4-3.4 1.6 1.6-3.4z" fill="currentColor" stroke="none" />
          </>
        )}
        {app.id === "terminal" && <path d="m3 5 3 3-3 3M8 11.5h5" />}
        {app.id === "inbox" && (
          <>
            <rect x="2" y="3.5" width="12" height="9" rx="1.5" />
            <path d="m2.5 4.5 5.5 4 5.5-4" />
          </>
        )}
      </svg>
    </span>
  );
}
