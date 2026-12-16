import { AssistantDemo } from "@/components/AssistantDemo";
import { SITE_URL } from "@/lib/site";
import { Download } from "@/components/Download";
import { FAQ } from "@/components/FAQ";
import { Features } from "@/components/Features";
import { Footer } from "@/components/Footer";
import { Hero } from "@/components/Hero";
import { LayoutsGallery } from "@/components/LayoutsGallery";
import { Nav } from "@/components/Nav";
import { Shortcuts } from "@/components/Shortcuts";
import { TryIt } from "@/components/TryIt";

export const metadata = { alternates: { canonical: `${SITE_URL}/` } };

export default function Home() {
  return (
    <>
      <a
        href="#main"
        className="sr-only z-[100] rounded-[10px] bg-raised px-4 py-2 font-medium shadow-panel focus:not-sr-only focus:fixed focus:top-3 focus:left-3"
      >
        Skip to content
      </a>
      <Nav />
      <main id="main">
        <Hero />
        <Features />
        <TryIt />
        <AssistantDemo />
        <LayoutsGallery />
        <Shortcuts />
        <Download />
        <FAQ />
      </main>
      <Footer />
    </>
  );
}
