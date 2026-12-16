import Link from "next/link";
import type { ReactNode } from "react";
import { Footer } from "./Footer";
import { Nav } from "./Nav";

/** Shell for plain text pages (privacy, support): nav, a readable column, footer. */
export function DocPage({ title, intro, children }: { title: string; intro?: ReactNode; children: ReactNode }) {
  return (
    <>
      <a
        href="#main"
        className="sr-only z-[100] rounded-[10px] bg-raised px-4 py-2 font-medium shadow-panel focus:not-sr-only focus:fixed focus:top-3 focus:left-3"
      >
        Skip to content
      </a>
      <Nav />
      <main id="main" className="mx-auto max-w-3xl px-5 pt-16 pb-24 sm:pt-24 sm:pb-32">
        <h1 className="text-[40px] leading-[1.06] font-bold tracking-[-0.03em] sm:text-[56px]">{title}</h1>
        {intro && <p className="mt-5 text-[18px] leading-relaxed text-muted sm:text-[20px]">{intro}</p>}
        <div className="mt-12 grid gap-4">{children}</div>
      </main>
      <Footer />
    </>
  );
}

export function DocSection({ id, title, children }: { id?: string; title: string; children: ReactNode }) {
  return (
    <section id={id} aria-labelledby={`${id ?? title}-h`} className="rounded-[20px] bg-raised p-6 shadow-card sm:p-8">
      <h2 id={`${id ?? title}-h`} className="text-[22px] font-semibold tracking-[-0.015em]">
        {title}
      </h2>
      <div className="mt-3 grid gap-3 text-[16px] leading-relaxed text-muted [&_strong]:font-semibold [&_strong]:text-fg">{children}</div>
    </section>
  );
}

function Anchor({ href, className, children }: { href: string; className: string; children: ReactNode }) {
  return href.startsWith("/") ? (
    <Link href={href} className={className}>
      {children}
    </Link>
  ) : (
    <a href={href} className={className}>
      {children}
    </a>
  );
}

export function DocLink({ href, children }: { href: string; children: ReactNode }) {
  return (
    <Anchor href={href} className="font-medium text-accent-text hover:underline">
      {children}
    </Anchor>
  );
}

export function Code({ children }: { children: ReactNode }) {
  return <code className="rounded-[6px] bg-fill px-1.5 py-0.5 font-mono text-[0.88em] text-fg break-words">{children}</code>;
}

export function CodeBlock({ children }: { children: string }) {
  return (
    <pre className="overflow-x-auto rounded-[12px] bg-[#1c1c1e] p-4 font-mono text-[13px] leading-[1.7] text-white/90 shadow-[inset_0_0_0_0.5px_rgb(255_255_255/0.08)]">
      <code>{children}</code>
    </pre>
  );
}

export function BulletList({ children }: { children: ReactNode }) {
  return <ul className="grid list-disc gap-2 pl-5 marker:text-subtle">{children}</ul>;
}
