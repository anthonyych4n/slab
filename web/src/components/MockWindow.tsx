import type { ReactNode } from "react";
import { AppIcon, type MockApp } from "./apps";

export const TITLE_BAR_HEIGHT = 26;

/**
 * The chrome and a content sketch for a fake app window. Purely visual: the
 * hero and the demo position it and wire up any interaction.
 */
export function MockWindowChrome({
  app,
  focused = true,
  titleBarProps,
  children,
}: {
  app: MockApp;
  focused?: boolean;
  titleBarProps?: React.HTMLAttributes<HTMLDivElement>;
  children?: ReactNode;
}) {
  return (
    <div
      className="flex h-full w-full flex-col overflow-hidden rounded-[12px] bg-[var(--window-bg)]"
      style={{ boxShadow: "var(--sh-window)" }}
    >
      <div
        {...titleBarProps}
        className={`relative flex shrink-0 items-center border-b border-hairline bg-[var(--window-chrome)] px-2.5 ${titleBarProps?.className ?? ""}`}
        style={{ height: TITLE_BAR_HEIGHT, ...titleBarProps?.style }}
      >
        <TrafficLights dimmed={!focused} />
        <div className="pointer-events-none absolute inset-x-12 flex items-center justify-center gap-1.5 truncate text-[11px] font-semibold text-muted">
          <AppIcon app={app} size={13} />
          <span className="truncate">{app.name}</span>
        </div>
      </div>
      <div className="@container relative min-h-0 flex-1 overflow-hidden">
        <WindowContent app={app} />
        {children}
      </div>
    </div>
  );
}

function TrafficLights({ dimmed }: { dimmed: boolean }) {
  const colors = dimmed ? ["var(--skeleton-strong)", "var(--skeleton-strong)", "var(--skeleton-strong)"] : ["#ff5f57", "#febc2e", "#28c840"];
  return (
    <div className="flex shrink-0 gap-[6px]" aria-hidden>
      {colors.map((c, i) => (
        <span
          key={i}
          className="block size-[9px] rounded-full"
          style={{ background: c, boxShadow: "inset 0 0 0 0.5px rgb(0 0 0 / 0.12)" }}
        />
      ))}
    </div>
  );
}

const bar = (w: string, strong = false) => (
  <span
    className="block h-[5px] shrink-0 rounded-full"
    style={{ width: w, background: strong ? "var(--skeleton-strong)" : "var(--skeleton)" }}
  />
);

/** Abstract content so each window reads as a different app at any size. */
function WindowContent({ app }: { app: MockApp }) {
  switch (app.id) {
    case "editor":
      return (
        <div className="flex h-full" aria-hidden>
          <div className="hidden w-[22%] max-w-24 shrink-0 flex-col gap-2 border-r border-hairline bg-fill p-2.5 @[220px]:flex">
            {["70%", "55%", "80%", "45%", "65%"].map((w, i) => (
              <span key={i}>{bar(w, i === 1)}</span>
            ))}
          </div>
          <div className="flex min-w-0 flex-1 flex-col gap-[7px] p-3 font-mono">
            {[
              ["12%", "40%"],
              ["20%", "30%", "18%"],
              ["8%", "52%"],
              ["20%", "22%"],
              ["20%", "34%", "12%"],
              ["8%"],
              ["12%", "46%"],
              ["20%", "28%", "20%"],
              ["8%", "38%"],
            ].map((row, i) => (
              <div key={i} className="flex gap-1.5">
                {row.map((w, j) => (
                  <span
                    key={j}
                    className="block h-[5px] rounded-full"
                    style={{
                      width: w,
                      background:
                        j === 1 ? "color-mix(in srgb, #7b7af0 45%, transparent)" : j === 2 ? "color-mix(in srgb, #30b0c7 45%, transparent)" : "var(--skeleton-strong)",
                    }}
                  />
                ))}
              </div>
            ))}
          </div>
        </div>
      );
    case "browser":
      return (
        <div className="flex h-full flex-col gap-2.5 p-3" aria-hidden>
          <div className="flex h-4 items-center rounded-full bg-fill px-2">{bar("40%")}</div>
          <div
            className="min-h-6 flex-[1.2] rounded-[6px]"
            style={{ background: "linear-gradient(135deg, color-mix(in srgb, #4cc3d9 40%, transparent), color-mix(in srgb, #7b7af0 30%, transparent))" }}
          />
          {bar("62%", true)}
          {bar("88%")}
          {bar("74%")}
          <div className="flex min-h-4 flex-1 gap-2">
            <div className="flex-1 rounded-[6px] bg-fill" />
            <div className="flex-1 rounded-[6px] bg-fill" />
          </div>
        </div>
      );
    case "terminal":
      return (
        <div className="flex h-full flex-col gap-[7px] bg-[#1c1c1e] p-3" aria-hidden>
          {[
            ["#28c840", "34%"],
            [null, "58%"],
            [null, "46%"],
            ["#28c840", "28%"],
            [null, "64%"],
            [null, "40%"],
            ["#28c840", "8%"],
          ].map(([dot, w], i) => (
            <div key={i} className="flex items-center gap-1.5">
              <span className="block h-[5px] w-[5px] rounded-full" style={{ background: dot ?? "transparent" }} />
              <span className="block h-[5px] rounded-full bg-white/20" style={{ width: w as string }} />
            </div>
          ))}
        </div>
      );
    case "inbox":
      return (
        <div className="flex h-full flex-col" aria-hidden>
          {[0, 1, 2, 3, 4, 5].map((i) => (
            <div key={i} className="flex items-center gap-2 border-b border-hairline px-3 py-2">
              <span className="block size-3.5 shrink-0 rounded-full" style={{ background: i === 0 ? "#ffb340" : "var(--skeleton-strong)" }} />
              <div className="flex min-w-0 flex-1 flex-col gap-1">
                {bar(i % 2 ? "42%" : "56%", true)}
                {bar(i % 2 ? "78%" : "68%")}
              </div>
            </div>
          ))}
        </div>
      );
  }
}
