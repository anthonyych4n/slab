import Link from "next/link";
import { RELEASES_URL, GITHUB_URL } from "@/lib/site";
import { SlabMark } from "./SlabMark";

export function Footer() {
  return (
    <footer className="border-t border-hairline">
      <div className="mx-auto flex max-w-6xl flex-col gap-6 px-5 py-10 text-[14px] text-muted sm:flex-row sm:items-center sm:justify-between">
        <div className="flex items-center gap-2.5">
          <SlabMark size={22} />
          <span className="font-semibold text-fg">Slab</span>
          <span>Snap layouts for macOS.</span>
        </div>
        <nav aria-label="Footer">
          <ul className="flex flex-wrap gap-x-5 gap-y-2">
            <li>
              <Link href="/#features" className="hover:text-fg">Features</Link>
            </li>
            <li>
              <Link href="/#mcp" className="hover:text-fg">MCP</Link>
            </li>
            <li>
              <Link href="/#layouts" className="hover:text-fg">Layouts</Link>
            </li>
            <li>
              <Link href="/#faq" className="hover:text-fg">FAQ</Link>
            </li>
            <li>
              <Link href="/support" className="hover:text-fg">Support</Link>
            </li>
            <li>
              <Link href="/privacy" className="hover:text-fg">Privacy</Link>
            </li>
            <li>
              <a href={RELEASES_URL} className="hover:text-fg">Releases</a>
            </li>
            <li>
              <a href={GITHUB_URL} className="hover:text-fg">GitHub</a>
            </li>
          </ul>
        </nav>
      </div>
      <p className="mx-auto max-w-6xl px-5 pb-10 text-[12px] text-subtle">
        Windows is a trademark of Microsoft Corporation. macOS is a trademark of Apple Inc. Slab is not affiliated with either.
      </p>
    </footer>
  );
}
