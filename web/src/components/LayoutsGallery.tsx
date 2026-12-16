import { BUILT_IN_LAYOUTS } from "@/lib/layouts";
import { LayoutGlyph } from "./LayoutGlyph";
import { Reveal } from "./Reveal";
import { SectionHeading } from "./SectionHeading";

/**
 * The 12 built-in layouts. Radii are concentric, as in the app:
 * zone 4px, inside a card of 10px (6px padding), inside a panel of 20px (10px padding).
 */
export function LayoutsGallery() {
  return (
    <section id="layouts" aria-labelledby="layouts-title" className="mx-auto max-w-6xl px-5 py-24 sm:py-32">
      <SectionHeading id="layouts-title" eyebrow="Layouts" title="Twelve layouts built in. Make as many more as you like.">
        From simple halves to a main window with two stacked helpers. Hover a zone to light it up.
      </SectionHeading>
      <Reveal>
        <ul className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-4">
          {BUILT_IN_LAYOUTS.map((layout) => (
            <li key={layout.id} className="glyph-hover rounded-[20px] bg-raised p-[10px] shadow-card transition-shadow duration-150 ease-out hover:shadow-card-hover">
              <div className="rounded-[10px] bg-fill p-[6px]">
                <LayoutGlyph zones={layout.zones} className="aspect-[16/10] w-full" label={`${layout.name} layout, ${layout.zones.length} zone${layout.zones.length > 1 ? "s" : ""}`} />
              </div>
              <p className="px-1 pt-2.5 pb-0.5 text-[14px] font-medium">{layout.name}</p>
            </li>
          ))}
        </ul>
      </Reveal>
    </section>
  );
}
