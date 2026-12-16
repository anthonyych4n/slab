import { APP_STORE_URL, DOWNLOAD_URL, GITHUB_URL, HAS_DMG, MIN_MACOS } from "@/lib/site";
import { ButtonLink } from "./Button";
import { HeroDesktop } from "./HeroDesktop";
import { DownloadIcon, GitHubIcon } from "./icons";

export function Hero() {
  return (
    <section id="top" aria-labelledby="hero-title" className="relative overflow-hidden">
      <div
        aria-hidden
        className="pointer-events-none absolute inset-x-0 -top-40 h-[640px] opacity-60"
        style={{ background: "radial-gradient(50% 50% at 50% 50%, color-mix(in srgb, var(--accent) 18%, transparent), transparent 70%)" }}
      />
      <div className="relative mx-auto max-w-6xl px-5 pt-16 pb-20 sm:pt-24 sm:pb-28">
        <div className="mx-auto max-w-3xl text-center">
          <p className="hero-in mb-5 inline-flex items-center gap-2 rounded-full bg-fill px-3 py-1 text-[13px] font-medium text-muted" style={{ animationDelay: "0ms" }}>
            <span className="size-1.5 rounded-full bg-accent" aria-hidden />
            A menu bar app for macOS
          </p>
          <h1
            id="hero-title"
            className="hero-in text-[44px] leading-[1.04] font-bold tracking-[-0.035em] sm:text-[68px]"
            style={{ animationDelay: "80ms" }}
          >
            Tile your Mac
            <br className="hidden sm:block" /> in one drag.
          </h1>
          <p className="hero-in mx-auto mt-6 max-w-xl text-[18px] leading-relaxed text-muted sm:text-[20px]" style={{ animationDelay: "160ms" }}>
            Slab brings Windows 11-style snap layouts to macOS. Drag a window to an edge, drop it on a layout, and fill the rest of your
            screen in two clicks.
          </p>
          <div className="hero-in mt-9 flex flex-col items-center justify-center gap-3 sm:flex-row sm:items-start" style={{ animationDelay: "240ms" }}>
            <div className="flex flex-col items-center gap-2">
              <ButtonLink href={DOWNLOAD_URL} className="pr-5.5 pl-4.5">
                {HAS_DMG ? <DownloadIcon className="size-5" /> : <GitHubIcon className="size-5" />}
                {HAS_DMG ? "Download for macOS" : "Build from source"}
              </ButtonLink>
              <span className="text-[13px] text-subtle">{MIN_MACOS}</span>
            </div>
            {APP_STORE_URL && (
              <ButtonLink href={APP_STORE_URL} variant="secondary" className="px-5">
                Mac App Store
              </ButtonLink>
            )}
            <ButtonLink href={HAS_DMG ? GITHUB_URL : "/#try-it"} variant="secondary" className="px-5">
              {HAS_DMG ? "View on GitHub" : "Try the demo"}
            </ButtonLink>
          </div>
        </div>
        <div className="hero-in mx-auto mt-14 max-w-5xl sm:mt-20" style={{ animationDelay: "360ms" }}>
          <HeroDesktop />
        </div>
      </div>
    </section>
  );
}
