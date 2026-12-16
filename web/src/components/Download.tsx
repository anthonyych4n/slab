import { APP_STORE_URL, DOWNLOAD_URL, GITHUB_URL, HAS_DMG, MIN_MACOS, RELEASES_URL } from "@/lib/site";
import { ButtonLink } from "./Button";
import { CopyButton } from "./CopyButton";
import { CheckIcon, DownloadIcon } from "./icons";
import { Reveal } from "./Reveal";
import { SlabMark } from "./SlabMark";

const BUILD_STEPS = [
  "git clone https://github.com/anthonyych4n/slab.git",
  "cd slab",
  "./scripts/run-local.sh",
];

export function Download() {
  return (
    <section id="download" aria-labelledby="download-title" className="mx-auto max-w-6xl px-5 py-24 sm:py-32">
      <div className="grid gap-4 lg:grid-cols-[1.05fr_1fr]">
        <Reveal className="h-full min-w-0">
          <div className="relative flex h-full flex-col items-start overflow-hidden rounded-[28px] bg-raised p-8 shadow-card sm:p-10">
            <div
              aria-hidden
              className="pointer-events-none absolute -top-24 -right-24 size-72 rounded-full opacity-50 blur-3xl"
              style={{ background: "color-mix(in srgb, var(--accent) 35%, transparent)" }}
            />
            <SlabMark size={64} className="mb-8" />
            <h2 id="download-title" className="text-[32px] leading-[1.1] font-bold tracking-[-0.025em] sm:text-[40px]">
              Get Slab for your Mac.
            </h2>
            <p className="mt-3 max-w-md text-[17px] leading-relaxed text-muted">
              {HAS_DMG
                ? "Open the disk image, drag Slab into Applications, then launch it from there."
                : "You can build Slab on your Mac today. The signed disk image will appear here after Apple notarizes the release."}
            </p>
            <div className="mt-8 flex flex-col gap-2">
              <div className="flex flex-wrap gap-3">
                <ButtonLink href={HAS_DMG ? DOWNLOAD_URL : RELEASES_URL} className="pr-5.5 pl-4.5">
                  {HAS_DMG && <DownloadIcon className="size-5" />}
                  {HAS_DMG ? "Download for macOS" : "Check GitHub Releases"}
                </ButtonLink>
                {APP_STORE_URL && (
                  <ButtonLink href={APP_STORE_URL} variant="secondary" className="px-5">
                    Mac App Store
                  </ButtonLink>
                )}
              </div>
            </div>
            <ul className="mt-auto grid gap-2.5 pt-10 text-[15px]">
              <li className="flex gap-2.5">
                <CheckIcon className="mt-1 size-4 shrink-0 text-accent" />
                <span>{MIN_MACOS}</span>
              </li>
              <li className="flex gap-2.5">
                <CheckIcon className="mt-1 size-4 shrink-0 text-accent" />
                <span>
                  Accessibility permission, granted in System Settings › Privacy &amp; Security › Accessibility
                </span>
              </li>
            </ul>
          </div>
        </Reveal>

        <Reveal className="h-full min-w-0" delay={0.08}>
          <div className="flex h-full flex-col rounded-[28px] bg-raised p-8 shadow-card sm:p-10">
            <h3 className="text-[22px] font-semibold tracking-[-0.015em]">Build from source</h3>
            <p className="mt-2 text-[15px] leading-relaxed text-muted">
              Use a Mac with Apple’s Command Line Tools and Swift 5.9 or later. To install the tools, run <code>xcode-select --install</code> first.
            </p>
            <div className="relative mt-6 rounded-[16px] bg-[#1c1c1e] text-[13px] leading-[1.9] text-white/90 shadow-[inset_0_0_0_0.5px_rgb(255_255_255/0.08)]">
              <div className="absolute top-1.5 right-1.5">
                <CopyButton text={BUILD_STEPS.join("\n")} />
              </div>
              <pre className="overflow-x-auto p-5 pr-14 font-mono">
                <code>
                  {BUILD_STEPS.map((s) => (
                    <span key={s} className="block">
                      <span className="text-white/40 select-none">$ </span>
                      {s}
                    </span>
                  ))}
                </code>
              </pre>
            </div>
            <p className="mt-5 text-[15px] leading-relaxed text-muted">
              The script builds and opens Slab. Look for the split rectangle in your menu bar. To reopen the same build, run <code>open build/Slab.app</code>.
            </p>
            <a href={GITHUB_URL} className="mt-auto self-start pt-6 text-[15px] font-medium text-accent-text hover:underline">
              Read the full README on GitHub
            </a>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
