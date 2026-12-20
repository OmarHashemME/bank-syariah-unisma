"use client";

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from "react";
import {
  BSS_MALANG_OFFICES,
  BSS_ROLES,
  type BssMalangOffice,
  type BssRoleDefinition,
} from "./bss-directory";

const STORAGE_KEY = "bss_malang_session_v1";

export type BssAuthStep = "welcome" | "signin" | "roles" | "workspace";

export interface BssPersonaState {
  readonly signedIn: boolean;
  readonly step: BssAuthStep;
  readonly fullName: string;
  readonly email: string;
  readonly roleCode: string;
  readonly officeCode: string;
}

const DEFAULT_STATE: BssPersonaState = {
  signedIn: false,
  step: "welcome",
  fullName: "",
  email: "",
  roleCode: "AO",
  officeCode: "KC-MLG-KLOJEN",
};

interface BssSessionContextValue {
  state: BssPersonaState;
  activeRole: BssRoleDefinition;
  activeOffice: BssMalangOffice;
  hydrated: boolean;
  setStep: (step: BssAuthStep) => void;
  setCredentials: (fullName: string, email: string) => void;
  selectRoleAndOffice: (
    roleCode: string,
    officeCode: string,
    onKernelSync?: (role: BssRoleDefinition, office: BssMalangOffice) => void
  ) => void;
  signOut: () => void;
}

const BssSessionContext = createContext<BssSessionContextValue | null>(null);

export function BssSessionProvider({
  children,
}: {
  children: React.ReactNode;
}) {
  const [state, setState] = useState<BssPersonaState>(DEFAULT_STATE);
  const [hydrated, setHydrated] = useState(false);

  useEffect(() => {
    try {
      const raw = window.localStorage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw) as Partial<BssPersonaState>;
        if (parsed && typeof parsed.signedIn === "boolean") {
          setState({
            signedIn: parsed.signedIn,
            step: parsed.signedIn ? "workspace" : "welcome",
            fullName: typeof parsed.fullName === "string" ? parsed.fullName : "",
            email: typeof parsed.email === "string" ? parsed.email : "",
            roleCode: typeof parsed.roleCode === "string" ? parsed.roleCode : "AO",
            officeCode:
              typeof parsed.officeCode === "string"
                ? parsed.officeCode
                : "KC-MLG-KLOJEN",
          });
        }
      }
    } catch {
      // Ignore storage read errors in restricted contexts
    } finally {
      setHydrated(true);
    }
  }, []);

  const persist = useCallback((next: BssPersonaState) => {
    setState(next);
    try {
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(next));
    } catch {
      // Ignore storage write errors
    }
  }, []);

  const setStep = useCallback(
    (step: BssAuthStep) => {
      setState((prev) => ({ ...prev, step }));
    },
    []
  );

  const setCredentials = useCallback((fullName: string, email: string) => {
    setState((prev) => ({
      ...prev,
      fullName: fullName.trim() || "BSS Participant",
      email: email.trim() || "participant@bss-malang.id",
      step: "roles",
    }));
  }, []);

  const selectRoleAndOffice = useCallback(
    (
      roleCode: string,
      officeCode: string,
      onKernelSync?: (role: BssRoleDefinition, office: BssMalangOffice) => void
    ) => {
      const role = BSS_ROLES.find((r) => r.code === roleCode) ?? BSS_ROLES[0];
      const office =
        BSS_MALANG_OFFICES.find((o) => o.code === officeCode) ??
        BSS_MALANG_OFFICES[1];
      const next: BssPersonaState = {
        signedIn: true,
        step: "workspace",
        fullName: state.fullName || "BSS Participant",
        email: state.email || role.defaultEmail,
        roleCode: role.code,
        officeCode: office.code,
      };
      persist(next);
      onKernelSync?.(role, office);
    },
    [persist, state.email, state.fullName]
  );

  const signOut = useCallback(() => {
    persist(DEFAULT_STATE);
  }, [persist]);

  const activeRole = useMemo(
    () => BSS_ROLES.find((r) => r.code === state.roleCode) ?? BSS_ROLES[0],
    [state.roleCode]
  );

  const activeOffice = useMemo(
    () =>
      BSS_MALANG_OFFICES.find((o) => o.code === state.officeCode) ??
      BSS_MALANG_OFFICES[1],
    [state.officeCode]
  );

  const value = useMemo<BssSessionContextValue>(
    () => ({
      state,
      activeRole,
      activeOffice,
      hydrated,
      setStep,
      setCredentials,
      selectRoleAndOffice,
      signOut,
    }),
    [
      activeOffice,
      activeRole,
      hydrated,
      selectRoleAndOffice,
      setCredentials,
      setStep,
      signOut,
      state,
    ]
  );

  return (
    <BssSessionContext.Provider value={value}>
      {children}
    </BssSessionContext.Provider>
  );
}

export function useBssSession(): BssSessionContextValue {
  const ctx = useContext(BssSessionContext);
  if (!ctx) {
    throw new Error("useBssSession must be used within BssSessionProvider.");
  }
  return ctx;
}
