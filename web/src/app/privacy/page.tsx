import type { Metadata } from "next";
import { BulletList, DocLink, DocPage, DocSection } from "@/components/DocPage";
import { ISSUES_URL, SITE_URL } from "@/lib/site";

export const metadata: Metadata = {
  title: "Privacy Policy · Slab",
  description: "How Slab uses Accessibility, what optional AI assistants can see, and how this website works.",
  alternates: { canonical: `${SITE_URL}/privacy/` },
};

export default function PrivacyPage() {
  return (
    <DocPage
      title="Privacy Policy"
      intro="Slab runs on your Mac. You control whether other software can access your window information through Slab."
    >
      <p className="text-[14px] text-subtle">Effective December 16, 2026</p>

      <DocSection title="The short version">
        <BulletList>
          <li>No account, no analytics, no tracking, no ads.</li>
          <li>Slab never sends your window data to its developer.</li>
          <li>If you enable AI assistant access, other software on your Mac can request information about your windows.</li>
        </BulletList>
      </DocSection>

      <DocSection title="The Slab app">
        <p>
          <strong>Settings and layouts.</strong> Your settings and custom layouts are stored on your Mac, in macOS preferences. Importing or
          exporting layouts writes a JSON file only to the place you choose.
        </p>
        <p>
          <strong>Accessibility permission.</strong> Slab asks for it so it can read window positions and titles, and move and resize
          windows. Slab uses this information in memory while it runs.
        </p>
        <p>
          <strong>Network.</strong> Slab does not connect to the internet by itself. It has no update checker, crash reporter or telemetry.
        </p>
      </DocSection>

      <DocSection title="AI assistant access">
        <p>
          Access is off by default. When you turn it on in Settings › AI Assistants, any program running under your Mac account
          can use Slab’s local connection to read visible app names, window titles, positions, display information and layouts.
          It can move or focus windows, launch apps and open HTTP or HTTPS links in your browser.
        </p>
        <p>
          Window titles can include private document names. An assistant may send results to its provider under its own privacy
          policy. Turn access off to close the connection and stop new requests.
        </p>
      </DocSection>

      <DocSection title="This website">
        <p>
          Vercel hosts the private preview. After you enter the password, a secure cookie keeps this browser signed in for
          24 hours. Clear site data to sign out sooner. See the <DocLink href="https://vercel.com/legal/privacy-policy">Vercel Privacy Policy</DocLink>.
        </p>
        <p>
          For public builds, GitHub Pages logs visitor IP addresses for security. We don’t add analytics or ad trackers.
          See the <DocLink href="https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement">GitHub Privacy Statement</DocLink>.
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
