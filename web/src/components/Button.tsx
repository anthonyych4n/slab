import Link from "next/link";
import type { ReactNode } from "react";

const styles = {
  primary:
    "bg-accent-button text-white shadow-[inset_0_1px_0_rgb(255_255_255/0.2),0_1px_2px_rgb(0_0_0/0.12),0_6px_20px_-6px_color-mix(in_srgb,var(--accent)_60%,transparent)] hover:bg-accent-button-hover",
  secondary: "bg-fill text-fg shadow-[inset_0_0_0_0.5px_var(--hairline)] hover:bg-fill-strong",
};

/** Link styled as a button. Scales to 0.96 on press. */
export function ButtonLink({
  href,
  children,
  variant = "primary",
  size = "lg",
  className = "",
  ...rest
}: {
  href: string;
  children: ReactNode;
  variant?: keyof typeof styles;
  size?: "md" | "lg";
  className?: string;
} & React.AnchorHTMLAttributes<HTMLAnchorElement>) {
  const sizing = size === "lg" ? "h-12 rounded-[14px] px-5 text-[16px]" : "h-9 rounded-[10px] px-3.5 text-[14px]";
  return (
    <Link
      href={href}
      className={`inline-flex items-center justify-center gap-2 font-semibold transition-[background-color,scale] duration-150 ease-out active:scale-[0.96] ${sizing} ${styles[variant]} ${className}`}
      {...rest}
    >
      {children}
    </Link>
  );
}
