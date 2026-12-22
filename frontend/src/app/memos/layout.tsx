import AppShell from "@/components/layout/AppShell";

export default function MemosLayout({ children }: { children: React.ReactNode }) {
  return <AppShell mainClassName="xl:flex xl:min-h-0 xl:overflow-hidden">{children}</AppShell>;
}
