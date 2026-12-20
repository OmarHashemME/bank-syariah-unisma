"use client";

import {
  Activity,
  AlertTriangle,
  ArrowLeftRight,
  Banknote,
  BookOpen,
  Building2,
  Calculator,
  CheckCircle2,
  ClipboardCheck,
  Coins,
  FileCheck2,
  FileSpreadsheet,
  FolderKanban,
  Landmark,
  Layers,
  LayoutGrid,
  Scale,
  ShieldCheck,
  Sprout,
  Store,
  Users,
  Vault,
  Wallet,
  type LucideIcon,
} from "lucide-react";

const ICON_MAP: Readonly<Record<string, LucideIcon>> = {
  Activity,
  AlertTriangle,
  ArrowLeftRight,
  Banknote,
  BookOpen,
  Building2,
  Calculator,
  CheckCircle2,
  ClipboardCheck,
  Coins,
  FileCheck2,
  FileSpreadsheet,
  FolderKanban,
  Landmark,
  Layers,
  LayoutGrid,
  Scale,
  ShieldCheck,
  Sprout,
  Store,
  Users,
  Vault,
  Wallet,
};

interface IconResolverProps {
  name: string;
  className?: string;
}

export function IconResolver({ name, className }: IconResolverProps) {
  const IconComponent = ICON_MAP[name] ?? LayoutGrid;
  return <IconComponent className={className} aria-hidden="true" />;
}
