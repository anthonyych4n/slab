"use client";

import dynamic from "next/dynamic";
import { useEffect, useRef, useState } from "react";

function Placeholder() {
  return (
    <div aria-hidden>
      <div className="wallpaper aspect-[4/3] w-full rounded-[14px] opacity-70 sm:aspect-[16/10]" style={{ boxShadow: "0 0 0 0.5px var(--hairline)" }} />
      <div className="mt-4 h-8" />
    </div>
  );
}

const SnapDemo = dynamic(() => import("./SnapDemo"), { ssr: false, loading: Placeholder });

/**
 * Loads the interactive demo only when its section nears the viewport, so its
 * code stays out of the first page load.
 */
export function DemoLoader() {
  const ref = useRef<HTMLDivElement>(null);
  const [show, setShow] = useState(false);

  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const io = new IntersectionObserver(
      ([entry]) => {
        if (entry.isIntersecting) {
          setShow(true);
          io.disconnect();
        }
      },
      { rootMargin: "800px 0px" },
    );
    io.observe(el);
    return () => io.disconnect();
  }, []);

  return <div ref={ref}>{show ? <SnapDemo /> : <Placeholder />}</div>;
}
