import type { Metadata } from "next";
import { Inter, JetBrains_Mono } from "next/font/google";
import "./globals.css";
import { getShellBootstrapState } from "@/lib/context";
import { serializeBigInts } from "@/lib/money";
import { AppShell } from "@/components/AppShell";

const inter = Inter({
  subsets: ["latin"],
  weight: ["400", "500", "600", "700"],
  variable: "--font-inter",
  display: "swap",
});

const jetbrainsMono = JetBrains_Mono({
  subsets: ["latin"],
  weight: ["400", "500", "600", "700"],
  variable: "--font-jetbrains-mono",
  display: "swap",
});

export const metadata: Metadata = {
  title: "Bank Syariah Simulator (BSS) — Malang Islamic Banking Lab",
  description:
    "Educational Indonesian Islamic Core Banking Simulator (Malang Edition) featuring 14 authentic BUS roles, 12 isolated applications, DSN-MUI 2026 compliance, PSAK 401–413 accounting, and WIB operations.",
  openGraph: {
    title: "Bank Syariah Simulator (BSS)",
    description:
      "Educational Indonesian Islamic Core Banking Simulator with 14 authentic BUS roles, Malang branch hierarchy, DSN-MUI 2026 compliance, and PSAK 401–413 accounting.",
    type: "website",
  },
  twitter: {
    card: "summary_large_image",
    title: "Bank Syariah Simulator (BSS)",
    description:
      "Educational Indonesian Islamic Core Banking Simulator with 14 authentic BUS roles, Malang branch hierarchy, DSN-MUI 2026 compliance, and PSAK 401–413 accounting.",
  },
};

export const dynamic = "force-dynamic";

export default async function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const bootstrap = await getShellBootstrapState();
  const serializedSnapshot = serializeBigInts(bootstrap.snapshot);

  return (
    <html
      lang="en"
      className={`${inter.variable} ${jetbrainsMono.variable}`}
    >
      <body suppressHydrationWarning>
        <AppShell
          initialSnapshot={serializedSnapshot}
          initialFirestoreConnected={bootstrap.firestoreConnected}
          initialHealth={
            bootstrap.initialHealth
              ? {
                  status: "ok",
                  projectId: bootstrap.initialHealth.projectId,
                  databaseId: bootstrap.initialHealth.databaseId,
                  credentialSource: bootstrap.initialHealth.credentialSource,
                  configSource: bootstrap.initialHealth.configSource,
                  latencyMs: bootstrap.initialHealth.latencyMs,
                  firestoreReachable: true,
                }
              : null
          }
        >
          {children}
        </AppShell>
      </body>
    </html>
  );
}
