"use client";

import { useEffect, useState } from "react";

function formatWibNow(): string {
  try {
    const now = new Date();
    const datePart = new Intl.DateTimeFormat("id-ID", {
      timeZone: "Asia/Jakarta",
      weekday: "short",
      day: "2-digit",
      month: "short",
      year: "numeric",
    }).format(now);
    const timePart = new Intl.DateTimeFormat("id-ID", {
      timeZone: "Asia/Jakarta",
      hour: "2-digit",
      minute: "2-digit",
      hour12: false,
    })
      .format(now)
      .replace(".", ":");
    return `${datePart} · ${timePart} WIB`;
  } catch {
    return "WIB (UTC+7)";
  }
}

export function WibClock() {
  const [label, setLabel] = useState<string>("WIB (UTC+7)");

  useEffect(() => {
    setLabel(formatWibNow());
    const id = window.setInterval(() => {
      setLabel(formatWibNow());
    }, 30_000);
    return () => window.clearInterval(id);
  }, []);

  return (
    <div
      title="Waktu Indonesia Barat (UTC+7) · Malang Hours: Mon–Thu 08:00–16:00 WIB, Fri 08:00–11:30 & 13:00–16:00 WIB"
      className="hidden h-7 items-center gap-1.5 rounded border border-white/20 bg-white/10 px-2.5 font-mono text-[11px] font-medium text-[#F1F8F5] lg:inline-flex whitespace-nowrap shrink-0 mizan-tabular"
    >
      <span
        className="h-1.5 w-1.5 rounded-full bg-[#52D69A]"
        aria-hidden="true"
      />
      <span>{label}</span>
    </div>
  );
}
