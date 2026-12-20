import "server-only";
import { cookies, headers } from "next/headers";
import { signHmacToken, verifyHmacToken } from "./crypto";
import { BankingError, ErrorCode } from "./errors";
import type { DemoActorId, DemoActorRole } from "./registry/app-registry";

export type { DemoActorId, DemoActorRole };

export type ActorRole = DemoActorRole | "AUDITOR";
export type ActorId = DemoActorId | "auditor_nina";

export interface ActorDescriptor {
  readonly id: ActorId;
  readonly displayName: string;
  readonly role: ActorRole;
  readonly title: string;
}

export interface ActorSession {
  readonly actorId: ActorId;
  readonly role: ActorRole;
  readonly officeId: string;
  readonly verifiedFromCookie: boolean;
}

const COOKIE_ACTOR = "x-demo-actor";
const COOKIE_OFFICE = "x-demo-office";

export const DEMO_ACTORS: readonly ActorDescriptor[] = [
  {
    id: "maker_omar",
    displayName: "Omar Al-Mansoor",
    role: "MAKER",
    title: "Operations Maker",
  },
  {
    id: "checker_sarah",
    displayName: "Sarah Haddad",
    role: "CHECKER",
    title: "Credit & Ledger Checker",
  },
  {
    id: "admin_root",
    displayName: "Tariq Al-Khatib",
    role: "ADMIN",
    title: "System Administrator",
  },
  {
    id: "teller_ali",
    displayName: "Ali Rahman",
    role: "TELLER",
    title: "Branch Head Teller",
  },
  {
    id: "auditor_nina",
    displayName: "Nina Al-Qadri",
    role: "AUDITOR",
    title: "Shariah & Internal Auditor (Read-Only)",
  },
] as const;

export const ALLOWED_ACTORS: ReadonlySet<ActorId> = new Set([
  "maker_omar",
  "checker_sarah",
  "admin_root",
  "teller_ali",
  "auditor_nina",
]);

export const ACTOR_ROLE_MAP: Readonly<Record<ActorId, ActorRole>> = {
  maker_omar: "MAKER",
  checker_sarah: "CHECKER",
  admin_root: "ADMIN",
  teller_ali: "TELLER",
  auditor_nina: "AUDITOR",
} as const;

/**
 * Canonical RBAC matrix for all registered command keys.
 * AUDITOR is strictly read-only and is NEVER granted mutation access.
 */
export const COMMAND_ALLOWED_ROLES: Readonly<
  Record<string, readonly ActorRole[]>
> = {
  // Ledger & Rules (1–10)
  "JOURNAL:POST_MANUAL": ["MAKER", "CHECKER", "ADMIN"],
  "JOURNAL:REVERSE": ["MAKER", "CHECKER", "ADMIN"],
  "COA:CREATE": ["MAKER", "CHECKER", "ADMIN"],
  "COA:UPDATE": ["MAKER", "CHECKER", "ADMIN"],
  "ACCOUNTING_RULE:CREATE": ["MAKER", "CHECKER", "ADMIN"],
  "ACCOUNTING_RULE:TOGGLE": ["MAKER", "CHECKER", "ADMIN"],
  "GL_CLOSURE:CREATE": ["MAKER", "CHECKER", "ADMIN"],
  "GL_CLOSURE:DELETE": ["MAKER", "CHECKER", "ADMIN"],
  "BUSINESS_DATE:ADVANCE": ["ADMIN", "CHECKER"],
  "MAKER_CHECKER:UPDATE_CONFIG": ["ADMIN", "MAKER", "CHECKER"],

  // Products & Parties (11–16)
  "PRODUCT_MAPPING:UPSERT": ["MAKER", "CHECKER", "ADMIN"],
  "OFFICE:CREATE": ["ADMIN", "MAKER", "CHECKER"],
  "PARTY:CREATE": ["MAKER", "CHECKER", "TELLER", "ADMIN"],
  "PARTY:TRANSITION_STATUS": ["MAKER", "CHECKER", "ADMIN"],
  "SUPPLIER:CREATE": ["MAKER", "CHECKER", "ADMIN"],
  "SUPPLIER:VERIFY": ["CHECKER", "ADMIN", "MAKER"],

  // Procurement (17–21)
  "PROCUREMENT_PO:CREATE": ["MAKER", "CHECKER", "ADMIN"],
  "PROCUREMENT_PO:APPROVE": ["CHECKER", "ADMIN", "MAKER"],
  "PROCUREMENT_PO:RECEIVE_GOODS": ["MAKER", "CHECKER", "ADMIN"],
  "PROCUREMENT_PO:SETTLE_SUPPLIER": ["MAKER", "CHECKER", "ADMIN"],
  "PROCUREMENT_PO:CANCEL": ["MAKER", "CHECKER", "ADMIN"],

  // Deposits & Teller (22–30)
  "TELLER_VAULT:FUND_VAULT": ["ADMIN", "CHECKER", "MAKER", "TELLER"],
  "TELLER_VAULT:ALLOCATE": ["ADMIN", "CHECKER", "MAKER", "TELLER"],
  "TELLER_SHIFT:OPEN": ["TELLER", "MAKER", "CHECKER", "ADMIN"],
  "TELLER_SHIFT:CLOSE": ["TELLER", "MAKER", "CHECKER", "ADMIN"],
  "DEPOSIT:OPEN": ["TELLER", "MAKER", "CHECKER", "ADMIN"],
  "DEPOSIT:TX": ["TELLER", "MAKER", "CHECKER", "ADMIN"],
  "DEPOSIT:PLACE_HOLD": ["TELLER", "MAKER", "CHECKER", "ADMIN"],
  "DEPOSIT:RELEASE_HOLD": ["TELLER", "MAKER", "CHECKER", "ADMIN"],
  "DEPOSIT:TRANSITION_STATUS": ["MAKER", "CHECKER", "ADMIN"],

  // Murabaha (31–40)
  "MURABAHA_CONTRACT:EXECUTE": ["MAKER", "CHECKER", "ADMIN"],
  "MURABAHA_CONTRACT:REPAY": ["MAKER", "CHECKER", "ADMIN"],
  "MURABAHA_CONTRACT:EARLY_SETTLE": ["MAKER", "CHECKER", "ADMIN"],
  "MURABAHA_CONTRACT:REVERSE_TX": ["MAKER", "CHECKER", "ADMIN"],
  "MURABAHA_CONTRACT:ACCRUE_MARGIN": ["MAKER", "CHECKER", "ADMIN"],
  "MURABAHA_CONTRACT:APPLY_OVERDUE": ["MAKER", "CHECKER", "ADMIN"],
  "MURABAHA_CONTRACT:PROVISION_PAR": ["MAKER", "CHECKER", "ADMIN"],
  "MURABAHA_CONTRACT:RESCHEDULE": ["MAKER", "CHECKER", "ADMIN"],
  "MURABAHA_CONTRACT:WRITE_OFF": ["MAKER", "CHECKER", "ADMIN"],
  "MURABAHA_CONTRACT:RECOVER_WRITEOFF": ["MAKER", "CHECKER", "ADMIN"],

  // Salam (41–46)
  "SALAM_CONTRACT:EXECUTE_ADVANCE": ["MAKER", "CHECKER", "ADMIN"],
  "SALAM_CONTRACT:FULFILL_DELIVERY": ["MAKER", "CHECKER", "ADMIN"],
  "SALAM_INVENTORY:SPOT_SALE": ["MAKER", "CHECKER", "ADMIN"],
  "SALAM_CONTRACT:EXTEND_MATURITY": ["MAKER", "CHECKER", "ADMIN"],
  "SALAM_CONTRACT:DECLARE_DEFAULT": ["MAKER", "CHECKER", "ADMIN"],
  "SALAM_CONTRACT:CANCEL_REFUND": ["MAKER", "CHECKER", "ADMIN"],

  // Investment & Equity (47–50)
  "INVESTMENT_POOL:SUBSCRIBE": ["MAKER", "CHECKER", "TELLER", "ADMIN"],
  "INVESTMENT_POOL:REDEEM": ["MAKER", "CHECKER", "TELLER", "ADMIN"],
  "INVESTMENT_POOL:DECLARE_DISTRIBUTION": ["MAKER", "CHECKER", "ADMIN"],
  "INVESTMENT_POOL:SETTLE_BATCH": ["CHECKER", "ADMIN"],
} as const;

export function getAllowedRolesForCommand(
  actionKey: string
): readonly ActorRole[] {
  const configured = COMMAND_ALLOWED_ROLES[actionKey];
  if (configured) {
    return configured;
  }
  return ["ADMIN", "CHECKER", "MAKER"];
}

export function assertRole(
  ctx: { readonly role: ActorRole; readonly actorId: string },
  allowedRoles: readonly ActorRole[],
  actionLabel?: string
): void {
  if (!allowedRoles.includes(ctx.role)) {
    const label = actionLabel ? ` for "${actionLabel}"` : "";
    throw new BankingError(
      "FORBIDDEN_ROLE",
      403,
      `Actor "${ctx.actorId}" with role "${ctx.role}" is not authorized${label}. Allowed roles: ${allowedRoles.join(", ")}.`
    );
  }
}

const DEFAULT_ACTOR: ActorId = "maker_omar";
const DEFAULT_OFFICE = "HO-001";
const OFFICE_ID_REGEX = /^[A-Z0-9_-]{2,32}$/;

export function getCookieSecret(): string {
  const configured = process.env.DEMO_COOKIE_SECRET?.trim();
  if (configured && configured.length > 0) {
    return configured;
  }
  const allowPreviewFallback =
    process.env.ENABLE_DEMO_SWITCHER?.trim().toLowerCase() === "true" ||
    process.env.AI_STUDIO_PREVIEW?.trim().toLowerCase() === "true";
  if (process.env.NODE_ENV === "production" && !allowPreviewFallback) {
    throw new BankingError(
      ErrorCode.INTERNAL_SERVER_ERROR,
      500,
      "DEMO_COOKIE_SECRET environment variable must be configured in production."
    );
  }
  return "v3-core-banking-demo-cookie-secret";
}

export async function getDemoActorSession(options?: {
  strict?: boolean;
}): Promise<ActorSession> {
  // MANDATORY Next.js 15+ async cookies()
  const cookieStore = await cookies();
  const secret = getCookieSecret();

  const rawActorCookie = cookieStore.get(COOKIE_ACTOR)?.value;
  const rawOfficeCookie = cookieStore.get(COOKIE_OFFICE)?.value;

  const verifiedActor = verifyHmacToken(rawActorCookie, secret);
  const verifiedOffice = verifyHmacToken(rawOfficeCookie, secret);

  const actorValid =
    verifiedActor !== null && ALLOWED_ACTORS.has(verifiedActor as ActorId);

  if (options?.strict && rawActorCookie !== undefined && !actorValid) {
    throw new BankingError(
      ErrorCode.AUTH_COOKIE_TAMPERED,
      401,
      "Session actor cookie failed HMAC verification."
    );
  }

  const officeValid =
    verifiedOffice !== null && OFFICE_ID_REGEX.test(verifiedOffice);

  if (options?.strict && rawOfficeCookie !== undefined && !officeValid) {
    throw new BankingError(
      ErrorCode.AUTH_COOKIE_TAMPERED,
      401,
      "Session office cookie failed HMAC verification."
    );
  }

  const actorId: ActorId = actorValid
    ? (verifiedActor as ActorId)
    : DEFAULT_ACTOR;

  return {
    actorId,
    role: ACTOR_ROLE_MAP[actorId],
    officeId: officeValid ? verifiedOffice : DEFAULT_OFFICE,
    verifiedFromCookie: actorValid,
  };
}

export async function setDemoActorCookie(
  actorId: ActorId,
  officeId?: string
): Promise<ActorSession> {
  if (!ALLOWED_ACTORS.has(actorId)) {
    throw new BankingError(
      ErrorCode.INVALID_ACTOR_ID,
      400,
      `Unsupported demo actor "${actorId}".`
    );
  }

  if (officeId !== undefined && !OFFICE_ID_REGEX.test(officeId)) {
    throw new BankingError(
      ErrorCode.INVALID_OFFICE_ID,
      400,
      `Invalid officeId "${officeId}".`
    );
  }

  const cookieStore = await cookies();
  const headerStore = await headers();
  const secret = getCookieSecret();

  const forwardedProto = headerStore.get("x-forwarded-proto");
  const isHttps =
    forwardedProto === "https" ||
    (forwardedProto === null && process.env.NODE_ENV === "production");

  const cookieOpts = isHttps
    ? {
        httpOnly: true,
        sameSite: "none" as const,
        secure: true,
        partitioned: true,
        path: "/",
      }
    : {
        httpOnly: true,
        sameSite: "lax" as const,
        secure: false,
        path: "/",
      };

  cookieStore.set(COOKIE_ACTOR, signHmacToken(actorId, secret), cookieOpts);

  let effectiveOffice = DEFAULT_OFFICE;
  if (officeId !== undefined) {
    cookieStore.set(COOKIE_OFFICE, signHmacToken(officeId, secret), cookieOpts);
    effectiveOffice = officeId;
  } else {
    const existingOffice = verifyHmacToken(
      cookieStore.get(COOKIE_OFFICE)?.value,
      secret
    );
    if (existingOffice && OFFICE_ID_REGEX.test(existingOffice)) {
      effectiveOffice = existingOffice;
    }
  }

  return {
    actorId,
    role: ACTOR_ROLE_MAP[actorId],
    officeId: effectiveOffice,
    verifiedFromCookie: true,
  };
}
