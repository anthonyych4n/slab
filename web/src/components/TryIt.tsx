import { DemoLoader } from "./demo/DemoLoader";
import { SectionHeading } from "./SectionHeading";

export function TryIt() {
  return (
    <section id="try-it" aria-labelledby="try-it-title" className="border-y border-hairline bg-raised/60 py-24 sm:py-32">
      <div className="mx-auto max-w-6xl px-5">
        <SectionHeading id="try-it-title" eyebrow="Try it" title="Go on, grab a window.">
          This desktop works like Slab does. Drag a title bar to an edge, pause at the top or sides to open the layout flyout, then let
          Snap Assist fill in the rest.
        </SectionHeading>
        <div className="mx-auto max-w-5xl">
          <DemoLoader />
        </div>
      </div>
    </section>
  );
}
