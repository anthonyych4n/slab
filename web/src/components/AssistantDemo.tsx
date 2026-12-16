"use client";

import { motion, useInView } from "motion/react";
import { useRef, useState } from "react";
import { LAYOUTS, toFrame } from "@/lib/layouts";
import { APPS } from "./apps";
import { DesktopFrame } from "./DesktopFrame";
import { LayoutGlyph } from "./LayoutGlyph";
import { MockWindowChrome } from "./MockWindow";
import { useReducedMotion } from "./useReducedMotion";

const examples = [
  { layout: LAYOUTS.mainLeftTwoRight, prompt: "Give my editor the left two thirds. Stack Browser and Terminal on the right.", zones: [0, 1, 2] },
  { layout: LAYOUTS.threeCol, prompt: "Put Terminal, Editor and Browser side by side, in that order.", zones: [1, 2, 0] },
  { layout: LAYOUTS.twoLeftMainRight, prompt: "Make the browser big on the right. Put Editor above Terminal on the left.", zones: [0, 2, 1] },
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
            Ask your assistant to arrange your Mac.
          </h2>
          <p className="mt-4 leading-relaxed text-muted">
            Connect Codex CLI, Claude Code, Claude Desktop or Cursor. Pick a sample prompt to see how Slab moves the windows.
          </p>
          <div className="mt-6 grid gap-2" role="group" aria-label="Sample prompts">
            {examples.map(({ layout, prompt }, index) => (
              <button key={layout.id} type="button" aria-pressed={choice === index} onClick={() => setChoice(index)}
                className="flex items-center gap-4 rounded-2xl border border-hairline bg-raised px-4 py-3 text-left text-[14px] leading-snug transition-colors hover:bg-fill aria-pressed:border-accent aria-pressed:bg-accent/5">
                <LayoutGlyph zones={layout.zones} active={choice === index} className="h-7 w-10 shrink-0" />
                {prompt}
              </button>
            ))}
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
                  <MockWindowChrome app={app} />
                </motion.div>
              );
            })}
          </DesktopFrame>
          <div role="status" className="mt-6 flex items-center justify-center gap-2 text-[13px] text-muted">
            <span>Simulation</span>·<code className="text-accent-text">apply_layout</code>· {example.layout.name}
          </div>
        </div>
      </div>
      <details className="mt-8 rounded-2xl border border-hairline bg-raised px-5 py-4">
        <summary className="cursor-pointer font-semibold">Connect your assistant to Slab</summary>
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
