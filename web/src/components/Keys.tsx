/** A run of keycaps, e.g. <Keys keys={["⌃", "⌥", "L"]} />. */
export function Keys({ keys, label }: { keys: string[]; label?: string }) {
  return (
    <span className="inline-flex items-center gap-1" aria-label={label}>
      {keys.map((k, i) => (
        <kbd key={i} className="keycap" aria-hidden={label ? true : undefined}>
          {k}
        </kbd>
      ))}
    </span>
  );
}
