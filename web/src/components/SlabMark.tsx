/**
 * Slab's mark: an accent tile holding one tall slab and two stacked ones
 * (the "Main + 2" layout). Proportions match `Design/SlabMark.swift`.
 */
export function SlabMark({ size = 28, className = "", title }: { size?: number; className?: string; title?: string }) {
  // All measurements are fractions of `size`, exactly as in the Swift view.
  const pad = 16;
  const gap = 7;
  const content = 100 - pad * 2;
  const mainW = (content - gap) * 0.58;
  const sideW = content - gap - mainW;
  const sideH = (content - gap) / 2;
  const innerRadius = Math.max(1, size * 0.26 - size * 0.16);

  return (
    <span
      role={title ? "img" : undefined}
      aria-label={title}
      aria-hidden={title ? undefined : true}
      className={`relative inline-block shrink-0 ${className}`}
      style={{
        width: size,
        height: size,
        borderRadius: size * 0.26,
        background:
          "linear-gradient(to bottom, color-mix(in srgb, var(--accent) 95%, transparent), color-mix(in srgb, var(--accent) 72%, transparent))",
        boxShadow: `inset 0 0 0 ${Math.max(0.5, size / 56)}px rgb(255 255 255 / 0.22), 0 ${size * 0.04}px ${size * 0.24}px color-mix(in srgb, var(--accent) 25%, transparent)`,
      }}
    >
      <span
        className="absolute bg-white"
        style={{ left: `${pad}%`, top: `${pad}%`, width: `${mainW}%`, height: `${content}%`, borderRadius: innerRadius }}
      />
      <span
        className="absolute bg-white/78"
        style={{ left: `${pad + mainW + gap}%`, top: `${pad}%`, width: `${sideW}%`, height: `${sideH}%`, borderRadius: innerRadius }}
      />
      <span
        className="absolute bg-white/58"
        style={{
          left: `${pad + mainW + gap}%`,
          top: `${pad + sideH + gap}%`,
          width: `${sideW}%`,
          height: `${sideH}%`,
          borderRadius: innerRadius,
        }}
      />
    </span>
  );
}
