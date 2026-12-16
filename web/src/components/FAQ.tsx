import Link from "next/link";
import { GITHUB_URL } from "@/lib/site";
import { ChevronIcon } from "./icons";
import { Reveal } from "./Reveal";
import { SectionHeading } from "./SectionHeading";

const QUESTIONS: { q: string; a: React.ReactNode }[] = [
  {
    q: "Why does Slab need Accessibility permission?",
    a: (
      <>
        macOS only lets an app move and resize other apps&apos; windows through the Accessibility API. Slab asks for it on first launch;
        you can grant it in System Settings › Privacy &amp; Security › Accessibility. Drag-to-snap and shortcuts stay off until you do.
        Slab uses it to find, move, and resize windows.
      </>
    ),
  },
  {
    q: "Does it work with multiple monitors?",
    a: "Yes. Each display gets its own snap edges, and edges shared between two displays are ignored, so dragging a window from one screen to the next works the way it always has.",
  },
  {
    q: "Which versions of macOS are supported?",
    a: "macOS 13 Ventura or later. You can build it with Apple’s Command Line Tools and Swift 5.9 or later.",
  },
  {
    q: "Can I use Slab with an AI assistant?",
    a: (
      <>
        Yes. Open Settings › AI Assistants and enable access to let a local client like Codex or Claude Code arrange windows,
        launch apps and open web links. Access is off by default. See the{" "}
        <a href={`${GITHUB_URL}/blob/main/docs/MCP.md`} className="font-medium text-accent-text hover:underline">
          setup guide
        </a>{" "}
        for permissions and examples.
      </>
    ),
  },
  {
    q: "Does Slab collect any data?",
    a: (
      <>
        Slab has no account, analytics or tracking. Optional AI clients can read window titles and may send them to their providers. Read the{" "}
        <Link href="/privacy" className="font-medium text-accent-text hover:underline">
          privacy policy
        </Link>
        .
      </>
    ),
  },
  {
    q: "Something isn\u2019t working. Where do I get help?",
    a: (
      <>
        See{" "}
        <Link href="/support" className="font-medium text-accent-text hover:underline">
          Support
        </Link>{" "}
        for troubleshooting steps, or open an issue on GitHub.
      </>
    ),
  },
  {
    q: "Will it get in the way of my Dock or normal dragging?",
    a: "No. The bottom edge never triggers a snap, so you won't snap by brushing the Dock. You can also change the hot zone size, or turn snap-on-drag off and use shortcuts only.",
  },
];

export function FAQ() {
  return (
    <section id="faq" aria-labelledby="faq-title" className="mx-auto max-w-6xl px-5 py-24 sm:py-32">
      <SectionHeading id="faq-title" eyebrow="FAQ" title="Questions, answered." />
      <Reveal className="mx-auto max-w-3xl">
        <div className="divide-y divide-hairline overflow-hidden rounded-[20px] bg-raised shadow-card">
          {QUESTIONS.map(({ q, a }) => (
            <details key={q} className="group">
              <summary className="flex cursor-pointer list-none items-center justify-between gap-4 px-6 py-5 text-[16px] font-medium transition-colors duration-150 ease-out hover:bg-fill focus-visible:-outline-offset-2 [&::-webkit-details-marker]:hidden">
                {q}
                <ChevronIcon className="size-4 shrink-0 text-subtle transition-transform duration-200 ease-out group-open:rotate-180" />
              </summary>
              <div className="px-6 pb-5 text-[15px] leading-relaxed text-muted">{a}</div>
            </details>
          ))}
        </div>
      </Reveal>
    </section>
  );
}
