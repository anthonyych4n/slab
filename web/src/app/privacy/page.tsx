import type { Metadata } from "next";
import { BulletList, DocLink, DocPage, DocSection } from "@/components/DocPage";
import { ISSUES_URL } from "@/lib/site";

export const metadata: Metadata = {
  title: "Privacy Policy · Slab",
  description: "Slab runs on your Mac, has no account, and collects nothing. Here is exactly what the app and this website do with data.",
  alternates: { canonical: "/privacy" },
};

export default function PrivacyPage() {
  return (
    <DocPage
      title="Privacy Policy"
      intro="Slab runs on your Mac and collects nothing. This page covers the app and this website."
    >
      <p className="text-[14px] text-subtle">Effective December 16, 2026</p>

      <DocSection title="The short version">
        <BulletList>
          <li>No account, no analytics, no tracking, no ads.</li>
          <li>The app makes no network requests of its own. It only opens a link, such as GitHub, when you click one.</li>
          <li>Nothing about you, your windows or your settings is sent to us or to anyone else by Slab.</li>
        </BulletList>
      </DocSection>

      <DocSection title="The Slab app">
        <p>
          <strong>Settings and layouts.</strong> Your settings and custom layouts are stored on your Mac, in macOS preferences. Importing or
          exporting layouts writes a JSON file only to the place you choose.
        </p>
        <p>
          <strong>Accessibility permission.</strong> Slab asks for it so it can read window positions and titles, and move and resize
          windows. That information stays on your Mac and is not stored or sent anywhere.
        </p>
        <p>
          <strong>Network.</strong> Slab does not connect to the internet by itself. It has no update checker, crash reporter or telemetry.
        </p>
      </DocSection>

      <DocSection title="AI assistant access (coming soon)">
        <p>
          This optional feature is not available yet and will be off by default. When you turn it on, AI tools running on your Mac, such as
          Claude Code or Codex, can ask Slab for the list of your open windows (app names, window titles and positions) and ask it to
          arrange them.
        </p>
        <p>
          Slab itself still sends nothing anywhere. But the AI tool may send what it receives to its provider, under that tool&apos;s own
          privacy policy. Leave the feature off if you don&apos;t want window titles to reach those tools.
        </p>
      </DocSection>

      <DocSection title="This website">
        <p>
          The site is hosted on <DocLink href="https://vercel.com">Vercel</DocLink>. It sets no cookies and has no analytics, ad or other
          third-party tracking scripts. It does not use external fonts or embeds.
        </p>
        <p>
          Like most hosts, Vercel may keep standard server logs, such as IP addresses and request details, for security and operations. See{" "}
          <DocLink href="https://vercel.com/legal/privacy-policy">Vercel&apos;s privacy policy</DocLink>.
        </p>
        <p>
          Links to GitHub and other sites are governed by those sites&apos; own policies once you follow them.
        </p>
      </DocSection>

      <DocSection title="Changes and contact">
        <p>If this policy changes, the new version and its effective date will appear on this page.</p>
        <p>
          Questions? Open an issue on <DocLink href={ISSUES_URL}>GitHub Issues</DocLink>.
        </p>
      </DocSection>
    </DocPage>
  );
}
