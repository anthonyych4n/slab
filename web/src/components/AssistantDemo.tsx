"use client";

import { motion, useInView } from "motion/react";
import { useRef, useState } from "react";
import { LAYOUTS, toFrame } from "@/lib/layouts";
import { APPS } from "./apps";
import { CopyButton } from "./CopyButton";
import { DesktopFrame } from "./DesktopFrame";
import { LayoutGlyph } from "./LayoutGlyph";
import { MockWindowChrome } from "./MockWindow";
import { useReducedMotion } from "./useReducedMotion";

const examples = [
  {
    layout: LAYOUTS.mainLeftTwoRight, zones: [0, 1, 2], title: "Find the failing test",
    prompt: "Run the checkout tests locally. Open the first failure in my editor and use Slab to stack the browser and test output on the right.",
    assistant: "Runs the test suite and opens the failing line.",
    slab: "Gives the editor two thirds of the screen and stacks Browser above Terminal.",
    result: "1 failed · checkout", screen: "Checkout",
  },
  {
    layout: LAYOUTS.threeCol, zones: [1, 2, 0], title: "Watch the bug happen",
    prompt: "Replay the failing checkout test in a visible Playwright browser. Pause before Place order and use Slab to line up Terminal, Editor and the browser.",
    assistant: "Uses Playwright to step through checkout and pause at the failing click.",
    slab: "Lines up the logs, source and visible browser so you can follow each step.",
    result: "Paused · click", screen: "Place order",
  },
  {
    layout: LAYOUTS.twoLeftMainRight, zones: [0, 2, 1], title: "Verify the fix",
    prompt: "Rerun the checkout test after my fix. Keep the browser open and use Slab to put it on the right with my code and logs on the left.",
    assistant: "Reruns the test and reports whether the confirmation page appeared.",
    slab: "Enlarges the browser and keeps the code and test output in view.",
    result: "1 passed", screen: "Order confirmed",
  },
];
const windows = [
  { app: APPS.editor, start: { x: 6, y: 7, w: 55, h: 65 } },
  { app: APPS.browser, start: { x: 41, y: 18, w: 53, h: 59 } },
  { app: APPS.terminal, start: { x: 20, y: 50, w: 44, h: 43 } },
];

export function AssistantDemo() {
  const [choice, setChoice] = useState(0);
  const screen = useRef<HTMLDivElement>(null);
  const visible = useInView(screen, { once: true, amount: 0.35 });
  const reduced = useReducedMotion();
  const example = examples[choice];
  const arranged = visible || reduced || choice !== 0;

  return (
    <section id="mcp" aria-labelledby="mcp-title" className="mx-auto max-w-6xl scroll-mt-14 px-5 pt-24 sm:pt-32">
      <div className="grid items-center gap-10 lg:grid-cols-[2fr_3fr] lg:gap-14">
        <div>
          <p className="mb-3 text-[13px] font-semibold tracking-wide text-accent-text uppercase">Slab MCP</p>
          <h2 id="mcp-title" className="text-[32px] leading-[1.1] font-bold tracking-[-0.025em] sm:text-[40px]">
            Watch your assistant debug a UI bug.
          </h2>
          <p className="mt-4 leading-relaxed text-muted">
            Your coding assistant runs the tests and drives Playwright. Slab MCP arranges the windows on your Mac so you can follow along. Try this simulated checkout bug.
          </p>
          <div className="mt-6 grid gap-2" role="group" aria-label="Sample prompts">
            {examples.map(({ layout, title }, index) => (
              <button key={layout.id} type="button" aria-pressed={choice === index} onClick={() => setChoice(index)}
                className="flex items-center gap-4 rounded-2xl border border-hairline bg-raised px-4 py-3 text-left text-[14px] leading-snug transition-colors hover:bg-fill aria-pressed:border-accent aria-pressed:bg-accent/5">
                <LayoutGlyph zones={layout.zones} active={choice === index} className="h-7 w-10 shrink-0" />
                <span className="font-medium">{index + 1}. {title}</span>
              </button>
            ))}
          </div>
          <div className="mt-4 flex items-start gap-1 rounded-2xl bg-[#1c1c20] p-3 text-[14px] text-white">
            <p className="p-1.5">{example.prompt}</p>
            <div className="shrink-0"><CopyButton key={choice} text={example.prompt} label="Copy prompt" /></div>
          </div>
        </div>
        <div ref={screen} className="min-w-0">
          <DesktopFrame className="aspect-[4/3] sm:aspect-[16/10]" label="Simulated Mac desktop">
            {windows.map(({ app, start }, index) => {
              const zone = example.layout.zones[example.zones[index]];
              const frame = arranged ? toFrame(zone.unit, 100, 100) : start;
              return (
                <motion.div key={app.id} data-window={app.id} className="absolute p-[3px]" initial={false}
                  animate={{ left: `${frame.x}%`, top: `${frame.y}%`, width: `${frame.w}%`, height: `${frame.h}%` }}
                  transition={reduced ? { duration: 0 } : { type: "spring", bounce: 0, visualDuration: 0.48, delay: index * 0.09 }}>
                  <MockWindowChrome app={app}>
                    {app.id === "browser" && (
                      <div className="absolute inset-0 grid place-items-center bg-raised p-1 text-center">
                        <span className="rounded-lg bg-accent/10 px-2 py-1.5 text-[11px] font-semibold text-accent-text @[200px]:text-[15px]">
                          {example.screen}
                        </span>
                      </div>
                    )}
                    {app.id === "terminal" && (
                      <div className="absolute inset-0 bg-[#1c1c20] p-2 font-mono text-[10px] text-white @[180px]:p-4 @[180px]:text-xs">
                        <div className="mb-2 text-white/70">$ playwright test</div>
                        <span className={["text-red-300", "text-amber-300", "text-emerald-300"][choice]}>{example.result}</span>
                      </div>
                    )}
                  </MockWindowChrome>
                </motion.div>
              );
            })}
          </DesktopFrame>
          <div role="status" className="mt-6 flex items-center justify-center gap-2 text-[13px] text-muted">
            <span>Simulation</span>·<code className="text-accent-text">apply_layout</code>· {example.layout.name}
          </div>
        </div>
      </div>
      <div aria-live="polite" className="mt-8 grid gap-4 text-[15px] leading-relaxed text-muted sm:grid-cols-2">
        <p><strong className="block text-fg">Your assistant</strong>{example.assistant}</p>
        <p><strong className="block text-fg">Slab MCP</strong>{example.slab}</p>
      </div>
      <details className="mt-8 rounded-2xl border border-hairline bg-raised px-5 py-4">
        <summary className="cursor-pointer font-semibold">Connect your assistant to Slab</summary>
        <p className="mt-4 text-[15px] text-muted">Use Codex CLI, Claude Code, Claude Desktop or Cursor. These examples need an assistant with local command access and a project with Playwright tests. Slab can also launch apps, open URLs and focus windows across displays.</p>
        <ol className="mt-4 list-decimal space-y-2 pl-5 text-[15px] text-muted">
          <li>Open the direct build of Slab and grant Accessibility permission in macOS.</li>
          <li>In Slab, go to Settings › AI Assistants and turn on Allow AI assistant access.</li>
          <li>Copy the setup snippet for your assistant, add it to that client and keep Slab running.</li>
        </ol>
        <p className="mt-4 text-[14px] text-muted">Access is off by default. While enabled, local software under your account can read window titles, move windows and open apps or links. Your assistant may send results to its provider. Turn access off in Slab to disconnect.</p>
      </details>
    </section>
  );
}
