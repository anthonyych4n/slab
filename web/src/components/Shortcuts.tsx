import { Keys } from "./Keys";
import { Reveal } from "./Reveal";
import { SectionHeading } from "./SectionHeading";

type Combo = { keys: string[]; label: string };
const c = (label: string, ...keys: string[]): Combo => ({ keys, label });

const ROWS: { action: string; combos: Combo[] }[] = [
  { action: "Snap left / right half", combos: [c("Control Option Left Arrow", "⌃", "⌥", "←"), c("Control Option Right Arrow", "⌃", "⌥", "→")] },
  { action: "Snap top / bottom half", combos: [c("Control Option Up Arrow", "⌃", "⌥", "↑"), c("Control Option Down Arrow", "⌃", "⌥", "↓")] },
  { action: "Top-left / top-right quarter", combos: [c("Control Option Keypad 7", "⌃", "⌥", "Keypad 7"), c("Control Option Keypad 9", "⌃", "⌥", "Keypad 9")] },
  {
    action: "Bottom-left / bottom-right quarter",
    combos: [c("Control Option Keypad 1", "⌃", "⌥", "Keypad 1"), c("Control Option Keypad 3", "⌃", "⌥", "Keypad 3")],
  },
  { action: "Full screen (non-native)", combos: [c("Control Option Return", "⌃", "⌥", "↩")] },
  { action: "Center window", combos: [c("Control Option C", "⌃", "⌥", "C")] },
  { action: "Almost maximize", combos: [c("Control Option Shift Return", "⌃", "⌥", "⇧", "↩")] },
  { action: "Previous / next display", combos: [c("Control Option Command Left", "⌃", "⌥", "⌘", "←"), c("Control Option Command Right", "⌃", "⌥", "⌘", "→")] },
  { action: "Open Layout Picker", combos: [c("Control Option L", "⌃", "⌥", "L")] },
  { action: "Unsnap", combos: [c("Control Option Z", "⌃", "⌥", "Z")] },
  { action: "Restore last snap group", combos: [c("Control Option G", "⌃", "⌥", "G")] },
];

export function Shortcuts() {
  return (
    <section id="shortcuts" aria-labelledby="shortcuts-title" className="mx-auto max-w-6xl px-5 py-24 sm:py-32">
      <SectionHeading id="shortcuts-title" eyebrow="Shortcuts" title="Keep your hands on the keyboard.">
        Defaults below. Every one can be rebound in Settings › Shortcuts.
      </SectionHeading>
      <Reveal className="mx-auto max-w-3xl">
        <div className="overflow-hidden rounded-[20px] bg-raised shadow-card">
          <table className="w-full text-left text-[15px]">
            <caption className="sr-only">Default keyboard shortcuts</caption>
            <thead>
              <tr className="text-[12px] font-semibold tracking-wide text-subtle uppercase">
                <th scope="col" className="px-5 pt-4 pb-2 font-semibold sm:px-6">
                  Action
                </th>
                <th scope="col" className="px-5 pt-4 pb-2 text-right font-semibold sm:px-6">
                  Shortcut
                </th>
              </tr>
            </thead>
            <tbody>
              {ROWS.map((row) => (
                <tr key={row.action} className="border-t border-hairline">
                  <th scope="row" className="px-5 py-3.5 font-normal sm:px-6">
                    {row.action}
                  </th>
                  <td className="px-5 py-3.5 sm:px-6">
                    <div className="flex flex-wrap items-center justify-end gap-x-2 gap-y-1.5">
                      {row.combos.map((combo, i) => (
                        <span key={combo.label} className="flex items-center gap-2">
                          {i > 0 && <span className="text-subtle" aria-hidden>/</span>}
                          <Keys keys={combo.keys} label={combo.label} />
                        </span>
                      ))}
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Reveal>
    </section>
  );
}
