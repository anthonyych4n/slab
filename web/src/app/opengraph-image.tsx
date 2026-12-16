import { ImageResponse } from "next/og";
import { LAYOUTS, toFrame } from "@/lib/layouts";

export const alt = "Slab: Windows 11-style snap layouts for macOS";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

const ACCENT = "#007aff";

function Mark({ s }: { s: number }) {
  const pad = s * 0.16;
  const gap = s * 0.07;
  const content = s - pad * 2;
  const mainW = (content - gap) * 0.58;
  const sideW = content - gap - mainW;
  const sideH = (content - gap) / 2;
  const r = s * 0.1;
  return (
    <div
      style={{
        width: s,
        height: s,
        borderRadius: s * 0.26,
        background: `linear-gradient(to bottom, ${ACCENT}, #2b8cff)`,
        display: "flex",
        position: "relative",
        boxShadow: "0 12px 40px rgba(0,122,255,0.35)",
      }}
    >
      <div style={{ position: "absolute", left: pad, top: pad, width: mainW, height: content, borderRadius: r, background: "#fff" }} />
      <div style={{ position: "absolute", left: pad + mainW + gap, top: pad, width: sideW, height: sideH, borderRadius: r, background: "rgba(255,255,255,0.78)" }} />
      <div
        style={{ position: "absolute", left: pad + mainW + gap, top: pad + sideH + gap, width: sideW, height: sideH, borderRadius: r, background: "rgba(255,255,255,0.58)" }}
      />
    </div>
  );
}

export default function OpengraphImage() {
  const W = 470;
  const H = 300;
  const gap = 10;
  const zones = LAYOUTS.mainLeftTwoRight.zones;
  return new ImageResponse(
    (
      <div
        style={{
          width: "100%",
          height: "100%",
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          padding: "0 90px",
          background: "radial-gradient(120% 120% at 0% 0%, #dce8fb 0%, #f5f5f7 55%, #ece6f7 100%)",
          fontFamily: "sans-serif",
        }}
      >
        <div style={{ display: "flex", flexDirection: "column", maxWidth: 520 }}>
          <div style={{ display: "flex", alignItems: "center", gap: 22 }}>
            <Mark s={84} />
            <div style={{ fontSize: 64, fontWeight: 700, color: "#1d1d1f", letterSpacing: -2 }}>Slab</div>
          </div>
          <div style={{ marginTop: 40, fontSize: 52, fontWeight: 700, lineHeight: 1.08, color: "#1d1d1f", letterSpacing: -1.5 }}>
            Snap layouts for macOS.
          </div>
          <div style={{ marginTop: 22, fontSize: 26, lineHeight: 1.4, color: "#55555c" }}>
            Drag, snap, and tile your windows from the menu bar.
          </div>
        </div>
        <div
          style={{
            width: W + 40,
            height: H + 40,
            borderRadius: 28,
            padding: 20,
            display: "flex",
            position: "relative",
            background: "rgba(255,255,255,0.75)",
            boxShadow: "0 0 0 1px rgba(0,0,0,0.08), 0 30px 60px -20px rgba(0,0,0,0.25)",
          }}
        >
          {zones.map((z, i) => {
            const f = toFrame(z.unit, W, H);
            return (
              <div
                key={z.id}
                style={{
                  position: "absolute",
                  left: 20 + f.x + gap / 2,
                  top: 20 + f.y + gap / 2,
                  width: f.w - gap,
                  height: f.h - gap,
                  borderRadius: 12,
                  background: i === 0 ? ACCENT : "rgba(0,122,255,0.2)",
                }}
              />
            );
          })}
        </div>
      </div>
    ),
    size,
  );
}
