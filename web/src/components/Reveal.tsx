"use client";

import { motion } from "motion/react";
import { useReducedMotion } from "./useReducedMotion";
import type { ReactNode } from "react";

const ease = [0.2, 0.9, 0.25, 1] as const;

/**
 * One-time entrance for a section as it scrolls into view. `delay` lets
 * siblings stagger (~80ms apart). Reduced motion keeps a plain fade.
 */
export function Reveal({ children, className, delay = 0 }: { children: ReactNode; className?: string; delay?: number }) {
  const reduce = useReducedMotion();
  return (
    <motion.div
      className={className}
      initial={reduce ? { opacity: 0 } : { opacity: 0, y: 14, filter: "blur(4px)" }}
      whileInView={{ opacity: 1, y: 0, filter: "blur(0px)" }}
      viewport={{ once: true, amount: 0.15 }}
      transition={{ duration: reduce ? 0.3 : 0.6, ease, delay }}
    >
      {children}
    </motion.div>
  );
}
