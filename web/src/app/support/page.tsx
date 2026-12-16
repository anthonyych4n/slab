import type { Metadata } from "next";
import { BulletList, Code, CodeBlock, DocLink, DocPage, DocSection } from "@/components/DocPage";
import { BUNDLE_ID, ISSUES_URL, MIN_MACOS, SITE_URL } from "@/lib/site";

export const metadata: Metadata = {
  title: "Support · Slab",
  description: "Get help with Slab: system requirements, troubleshooting snapping and shortcuts, and how to uninstall.",
  alternates: { canonical: `${SITE_URL}/support/` },
};

export default function SupportPage() {
  return (
    <DocPage title="Support" intro="Something not working, or a question about Slab? Start here.">
      <DocSection id="help" title="Get help">
        <p>
          The best place to ask a question, report a bug or suggest a feature is{" "}
          <DocLink href={ISSUES_URL}>GitHub Issues</DocLink>. Include your macOS version and what you expected to happen. Remove private window titles and document names before posting.
        </p>
        <p>
          Quick answers are in the <DocLink href="/#faq">FAQ</DocLink>.
        </p>
      </DocSection>

      <DocSection id="requirements" title="System requirements">
        <BulletList>
          <li>{MIN_MACOS}</li>
          <li>Accessibility permission, so Slab can move and resize windows</li>
        </BulletList>
      </DocSection>

      <DocSection id="not-snapping" title="Slab isn’t snapping">
        <p>This is almost always the Accessibility permission. Open System Settings › Privacy &amp; Security › Accessibility, then:</p>
        <BulletList>
          <li>Turn Slab off and on again, or</li>
          <li>Remove Slab from the list with the minus button and add it back.</li>
        </BulletList>
        <p>If that doesn&apos;t help, reset the permission in Terminal and relaunch Slab:</p>
        <CodeBlock>{`tccutil reset Accessibility ${BUNDLE_ID}`}</CodeBlock>
        <p>Slab will ask for access again the next time it opens.</p>
      </DocSection>

      <DocSection id="shortcuts" title="Shortcuts don’t fire">
        <p>
          Another app may be using the same key combination. Change either one: in Slab, open Settings › Shortcuts and record a new
          shortcut. Also check that Slab is running (its icon is in the menu bar) and that the permission above is on.
        </p>
      </DocSection>

      <DocSection id="assistants" title="Connecting an AI assistant">
        <p>
          Open Settings › AI Assistants, turn on access and copy the setup for your client. Keep Slab running and check for
          “Listening”. The <DocLink href="https://github.com/anthonyych4n/slab/blob/main/docs/MCP.md">Slab MCP guide</DocLink>{" "}
          covers the tools and what they can see.
        </p>
      </DocSection>

      <DocSection id="uninstall" title="Uninstall">
        <BulletList>
          <li>Choose Quit Slab from the menu bar icon.</li>
          <li>Delete Slab from your Applications folder.</li>
          <li>
            Optional: remove its saved settings and custom layouts with <Code>defaults delete {BUNDLE_ID}</Code> in Terminal.
          </li>
        </BulletList>
      </DocSection>
    </DocPage>
  );
}
