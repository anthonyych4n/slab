import Link from "next/link";
import { DOWNLOAD_URL, GITHUB_URL, HAS_DMG } from "@/lib/site";
import { ButtonLink } from "./Button";
import { GitHubIcon } from "./icons";
import { SlabMark } from "./SlabMark";

const LINKS = [
  { href: "/#features", label: "Features" },
  { href: "/#try-it", label: "Try it" },
  { href: "/#mcp", label: "MCP" },
  { href: "/#shortcuts", label: "Shortcuts" },
  { href: "/#download", label: "Install" },
  { href: "/support", label: "Support" },
];

export function Nav() {
  return (
    <header className="sticky top-0 z-50 border-b border-hairline bg-bg/72 backdrop-blur-xl backdrop-saturate-180">
      <nav aria-label="Main" className="mx-auto flex h-14 max-w-6xl items-center gap-6 px-5">
        <Link href="/" className="-m-1 flex items-center gap-2.5 rounded-[10px] p-1 text-[17px] font-semibold tracking-[-0.01em]">
          <SlabMark size={26} />
          Slab
        </Link>
        <ul className="hidden items-center gap-1 text-[14px] text-muted md:flex">
          {LINKS.map((l) => (
            <li key={l.href}>
              <Link href={l.href} className="rounded-[8px] px-2.5 py-1.5 transition-colors duration-150 ease-out hover:bg-fill hover:text-fg">
                {l.label}
              </Link>
            </li>
          ))}
        </ul>
        <div className="ml-auto flex items-center gap-1.5">
          <a
            href={GITHUB_URL}
            className="flex size-10 items-center justify-center rounded-[10px] text-muted transition-colors duration-150 ease-out hover:bg-fill hover:text-fg"
            aria-label="Slab on GitHub"
          >
            <GitHubIcon className="size-5" />
          </a>
          <ButtonLink href={DOWNLOAD_URL} size="md">
            {HAS_DMG ? "Download" : "Get Slab"}
          </ButtonLink>
        </div>
      </nav>
    </header>
  );
}
