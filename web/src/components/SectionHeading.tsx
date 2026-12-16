import { Reveal } from "./Reveal";

export function SectionHeading({ eyebrow, title, children, id }: { eyebrow: string; title: string; children?: React.ReactNode; id: string }) {
  return (
    <Reveal className="mx-auto mb-12 max-w-2xl text-center sm:mb-16">
      <p className="mb-3 text-[13px] font-semibold tracking-wide text-accent-text uppercase">{eyebrow}</p>
      <h2 id={id} className="text-[32px] leading-[1.1] font-bold tracking-[-0.025em] sm:text-[44px]">
        {title}
      </h2>
      {children && <p className="mt-4 text-[17px] leading-relaxed text-muted">{children}</p>}
    </Reveal>
  );
}
