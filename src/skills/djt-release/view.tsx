import { useEffect, useState, type ReactNode } from "react";
import { useHub } from "djt-hub";

type Status = "pending" | "running" | "waiting" | "done" | "failed" | "skipped" | "blocked" | "missing";
type Turn = "agent" | "you" | "external";

const STATUS: Record<string, { label: string; text: string; tint: string; icon: string }> = {
  pending: { label: "Pending", text: "text-muted", tint: "border-line", icon: "circle" },
  running: { label: "Running", text: "text-info", tint: "border-info/40 bg-info/10", icon: "running" },
  waiting: { label: "Your turn", text: "text-warn", tint: "border-warn/40 bg-warn/10", icon: "hand" },
  blocked: { label: "Blocked", text: "text-muted", tint: "border-line", icon: "alert" },
  done: { label: "Done", text: "text-ok", tint: "border-line", icon: "check" },
  failed: { label: "Failed", text: "text-bad", tint: "border-bad/40 bg-bad/10", icon: "x" },
  missing: { label: "Missing", text: "text-bad", tint: "border-bad/40 bg-bad/10", icon: "alert" },
  skipped: { label: "Skipped", text: "text-muted", tint: "border-line", icon: "minus" },
};

const PATHS: Record<string, string> = {
  circle: "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z",
  check: "M20 6 9 17l-5-5",
  x: "M18 6 6 18M6 6l12 12",
  minus: "M5 12h14",
  alert: "M12 9v4m0 4h.01M10.3 3.9 1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z",
  hand: "M12 8v4l2.5 2.5M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z",
  video: "m22 8-6 4 6 4V8zM2 6h14v12H2z",
  chat: "M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z",
  ticket: "M3 7a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v3a2 2 0 0 0 0 4v3a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-3a2 2 0 0 0 0-4zM13 5v2m0 4v2m0 4v2",
  doc: "M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8zM14 2v6h6M8 13h8M8 17h5",
  link: "M7 17 17 7M8 7h9v9",
  eye: "M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z",
};

function Icon({ name, className = "", live = false }: { name: string; className?: string; live?: boolean }) {
  if (name === "running") {
    return (
      <span className={`relative inline-flex h-3.5 w-3.5 items-center justify-center ${className}`}>
        {live && <span className="absolute h-3.5 w-3.5 rounded-full bg-info/30 animate-ping motion-reduce:animate-none" />}
        <span className="h-2 w-2 rounded-full bg-info" />
      </span>
    );
  }
  return (
    <svg viewBox="0 0 24 24" className={`h-3.5 w-3.5 shrink-0 ${className}`} fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d={PATHS[name] || PATHS.circle} />
    </svg>
  );
}

function Pill({ status, label }: { status: string; label?: string }) {
  const s = STATUS[status] || STATUS.pending;
  return (
    <span className={`inline-flex items-center gap-1.5 rounded-sm border px-1.5 py-0.5 text-xs font-medium ${s.text} ${s.tint}`}>
      <Icon name={s.icon} />
      {label || s.label}
    </span>
  );
}

function toMs(t?: string | number) {
  if (t === undefined || t === null || t === "") return undefined;
  if (typeof t === "number") return t < 1e12 ? t * 1000 : t;
  const n = Date.parse(t);
  return Number.isNaN(n) ? undefined : n;
}

function useNow(ms = 1000) {
  const [now, setNow] = useState(Date.now());
  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), ms);
    return () => clearInterval(id);
  }, [ms]);
  return now;
}

function ago(t: string | number | undefined, now: number) {
  const ms = toMs(t);
  if (ms === undefined) return "—";
  const s = Math.max(0, Math.round((now - ms) / 1000));
  if (s < 60) return `${s}s ago`;
  if (s < 3600) return `${Math.floor(s / 60)}m ago`;
  if (s < 86400) return `${Math.floor(s / 3600)}h ${Math.floor((s % 3600) / 60)}m ago`;
  return `${Math.floor(s / 86400)}d ago`;
}

function countdown(t: string | number | undefined, now: number) {
  const ms = toMs(t);
  if (ms === undefined) return undefined;
  const d = Math.round((ms - now) / 1000);
  const a = Math.abs(d);
  const h = Math.floor(a / 3600);
  const m = Math.floor((a % 3600) / 60);
  const body = h >= 24 ? `${Math.floor(h / 24)}d ${h % 24}h` : `${h}h ${String(m).padStart(2, "0")}m`;
  return d >= 0 ? `T-${body}` : `T+${body}`;
}

function SectionLabel({ children }: { children: ReactNode }) {
  return <div className="font-mono text-xs uppercase tracking-label text-muted">{children}</div>;
}

function Card({ title, eyebrow, aside, children, className = "" }: { title: string; eyebrow?: ReactNode; aside?: ReactNode; children: ReactNode; className?: string }) {
  return (
    <section className={`rounded-md border border-line bg-surface ${className}`}>
      <header className="flex items-start justify-between gap-3 border-b border-line px-4 py-3">
        <div className="min-w-0">
          {eyebrow && <SectionLabel>{eyebrow}</SectionLabel>}
          <h2 className="truncate text-sm font-semibold text-ink">{title}</h2>
        </div>
        {aside && <div className="shrink-0 text-xs text-muted">{aside}</div>}
      </header>
      <div className="p-4">{children}</div>
    </section>
  );
}

function EmptyNote({ children }: { children: ReactNode }) {
  return <p className="text-sm text-muted">{children}</p>;
}

function Ext({ href, children, className = "" }: { href?: string; children: ReactNode; className?: string }) {
  if (!href) return <span className={className}>{children}</span>;
  return (
    <a href={href} target="_blank" rel="noreferrer" className={`underline decoration-line underline-offset-2 hover:decoration-ink ${className}`}>
      {children}
    </a>
  );
}


function Header({ now }: { now: number }) {
  const { get, attached } = useHub();
  const rel = (get("release") || {}) as { name?: string; phase?: string; window?: { start?: string; label?: string }; updated_at?: string };
  const room = (get("room") || []) as { kind: string; label: string; href?: string; detail?: string }[];
  const roles = (get("roles") || []) as { role: string; who: string }[];
  const turn = (get("now.turn") || "agent") as Turn;
  const phases = (get("plan") || []) as { id: string; label: string }[];
  const phase = phases.find((p) => p.id === rel.phase);
  const kindIcon: Record<string, string> = { call: "video", chat: "chat", ticket: "ticket", doc: "doc" };
  return (
    <header className="sticky top-0 z-10 border-b border-line bg-bg/95 backdrop-blur-sm">
      <div className="mx-auto flex max-w-[1600px] flex-wrap items-center gap-x-6 gap-y-2 px-4 py-3">
        <div className="min-w-0">
          <SectionLabel>Release</SectionLabel>
          <h1 className="truncate font-display text-xl font-semibold tracking-tight text-ink">{rel.name || "Untitled release"}</h1>
        </div>
        <dl className="flex flex-wrap items-center gap-x-6 gap-y-1 text-xs">
          <div>
            <dt className="text-muted">Phase</dt>
            <dd className="font-medium text-ink">{phase?.label || rel.phase || "—"}</dd>
          </div>
          <div>
            <dt className="text-muted">Window</dt>
            <dd className="font-medium text-ink">
              {rel.window?.label || "—"} <span className="font-mono text-muted">{countdown(rel.window?.start, now)}</span>
            </dd>
          </div>
          <div>
            <dt className="text-muted">Turn</dt>
            <dd className={`font-medium ${turn === "you" ? "text-warn" : "text-ink"}`}>{turn === "you" ? "You" : turn === "external" ? "Waiting on others" : "Agent"}</dd>
          </div>
          <div>
            <dt className="text-muted">Updated</dt>
            <dd className="flex items-center gap-1.5 font-medium text-ink">
              <span className={`h-1.5 w-1.5 rounded-full ${attached ? "border border-ok" : "bg-bad"}`} />
              {attached ? ago(rel.updated_at, now) : "Agent offline"}
            </dd>
          </div>
        </dl>
        <nav aria-label="Release room" className="ml-auto flex flex-wrap items-center gap-2">
          {room.map((r) => (
            <a key={r.href || r.label} href={r.href} target="_blank" rel="noreferrer" title={r.detail}
              className="inline-flex items-center gap-2 rounded-sm border border-line bg-surface px-2.5 py-1.5 text-xs text-ink transition-colors duration-150 hover:border-muted">
              <Icon name={kindIcon[r.kind] || "link"} className="text-muted" />
              {r.label}
            </a>
          ))}
        </nav>
      </div>
      {roles.length > 0 && (
        <div className="mx-auto flex max-w-[1600px] flex-wrap gap-x-5 gap-y-1 border-t border-line px-4 py-1.5 text-xs">
          {roles.map((r) => (
            <span key={r.role}><span className="text-muted">{r.role}</span> <span className="text-ink">{r.who}</span></span>
          ))}
        </div>
      )}
    </header>
  );
}


type Change = { key: string; href?: string; title?: string; state?: string };
type Task = { id: string; key?: string; href?: string; title: string; repo?: string; env?: string; from?: string; to?: string; owner?: string; status: Status; state?: string; gap?: string; waits_on?: string; changes?: Change[] };
type Wave = { id: string; label: string; note?: string; tasks: Task[] };

function TaskRow({ t, n }: { t: Task; n: string }) {
  const [open, setOpen] = useState(true);
  const changes = t.changes || [];
  return (
    <li className={`rounded-sm border ${t.gap ? "border-bad/40 bg-bad/10" : "border-line"} px-3 py-2.5`}>
      <div className="flex flex-wrap items-start gap-x-3 gap-y-1.5">
        <span className="w-6 pt-0.5 font-mono text-xs text-muted">{n}</span>
        <div className="min-w-0 flex-1">
          <div className="flex flex-wrap items-center gap-x-2 gap-y-1">
            {t.key ? <Ext href={t.href} className="font-mono text-xs text-ink">{t.key}</Ext> : <span className="font-mono text-xs text-bad">no deploy task</span>}
            <span className="text-sm text-ink">{t.title}</span>
          </div>
          <div className="mt-1 flex flex-wrap gap-x-4 gap-y-0.5 text-xs text-muted">
            {t.repo && <span className="font-mono">{t.repo}</span>}
            {t.env && <span>{t.env}</span>}
            {(t.from || t.to) && <span className="font-mono">{t.from || "?"} <span className="text-faint">→</span> <span className="text-ink">{t.to || "?"}</span></span>}
            {t.owner && <span>Owner {t.owner}</span>}
            {t.state && <span>Ticket: {t.state}</span>}
            {t.waits_on && <span className="text-ink">Waits on {t.waits_on}</span>}
          </div>
          {t.gap && <p className="mt-1.5 text-xs text-bad">{t.gap}</p>}
        </div>
        <Pill status={t.status} />
      </div>
      {changes.length > 0 && (
        <div className="mt-2 pl-9">
          <button onClick={() => setOpen(!open)} className="text-xs text-muted hover:text-ink">
            {open ? "Hide" : "Show"} {changes.length} linked change{changes.length > 1 ? "s" : ""}
          </button>
          {open && (
            <ul className="mt-1.5 space-y-1 border-l border-line pl-3">
              {changes.map((c) => (
                <li key={c.key} className="flex flex-wrap items-baseline gap-x-2 text-xs">
                  <Ext href={c.href} className="font-mono text-ink">{c.key}</Ext>
                  <span className="text-muted">{c.title}</span>
                  {c.state && <span className="text-faint">· {c.state}</span>}
                </li>
              ))}
            </ul>
          )}
        </div>
      )}
    </li>
  );
}

function WorkItems() {
  const { get } = useHub();
  const parent = (get("work.parent") || {}) as { key?: string; href?: string; title?: string; state?: string; note?: string };
  const waves = (get("work.waves") || []) as Wave[];
  const all = waves.flatMap((w) => w.tasks);
  const done = all.filter((t) => t.status === "done").length;
  const gaps = all.filter((t) => t.gap).length;
  return (
    <Card eyebrow="Work items · release order" title={parent.title || "Release plan"}
      aside={<span className="font-mono">{done}/{all.length} done{gaps ? <span className="text-bad"> · {gaps} gap{gaps > 1 ? "s" : ""}</span> : null}</span>}>
      <div className="mb-4 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs">
        <span className="text-muted">Parent</span>
        <Ext href={parent.href} className="font-mono text-ink">{parent.key || "—"}</Ext>
        {parent.state && <span className="text-muted">{parent.state}</span>}
        {parent.note && <span className="text-muted">· {parent.note}</span>}
      </div>
      {waves.length === 0 ? <EmptyNote>No deploy tasks yet. The agent adds them as it finds them.</EmptyNote> : (
        <ol className="space-y-5">
          {waves.map((w, wi) => (
            <li key={w.id}>
              <div className="mb-2 flex items-baseline gap-2">
                <span className="font-mono text-xs text-muted">W{wi + 1}</span>
                <h3 className="text-sm font-semibold text-ink">{w.label}</h3>
                {w.note && <span className="text-xs text-muted">{w.note}</span>}
              </div>
              <ul className="space-y-2">
                {w.tasks.map((t, ti) => <TaskRow key={t.id} t={t} n={`${wi + 1}.${ti + 1}`} />)}
              </ul>
            </li>
          ))}
        </ol>
      )}
    </Card>
  );
}


type Ask = {
  id: string;
  kind: "confirm" | "result" | "gate" | "choice";
  title: string;
  detail?: string;
  steps?: string[];
  command?: string;
  options?: string[];
  confirm_label?: string;
  approve_label?: string;
  reject_label?: string;
};

function AskForm({ ask }: { ask: Ask }) {
  const { emit, canAct } = useHub();
  const [outcome, setOutcome] = useState("");
  const [evidence, setEvidence] = useState("");
  const [note, setNote] = useState("");
  const [sent, setSent] = useState(false);
  useEffect(() => { setOutcome(""); setEvidence(""); setNote(""); setSent(false); }, [ask.id]);
  const send = async (type: string, payload: Record<string, unknown>) => {
    if (sent) return;
    setSent(true);
    const delivered = await emit(type, { ask: ask.id, ...payload });
    if (!delivered) setSent(false);
  };
  const locked = !canAct || sent;
  const noteNeeded = ask.kind === "result" && (outcome === "fail" || outcome === "skipped") && !note.trim();
  const btn = "rounded-sm px-3 py-2 text-sm font-semibold transition-opacity duration-150 disabled:cursor-not-allowed disabled:opacity-40";
  const field = "w-full rounded-sm border border-line bg-bg px-2.5 py-2 text-sm text-ink placeholder:text-faint focus:border-muted focus:outline-none";
  return (
    <div className="space-y-3">
      {sent && <p className="text-xs text-muted">Sent. Waiting for the agent.</p>}
      {ask.steps && ask.steps.length > 0 && (
        <ol className="space-y-1.5 text-sm text-ink">
          {ask.steps.map((s, i) => (
            <li key={i} className="flex gap-2"><span className="font-mono text-xs text-muted pt-0.5">{i + 1}</span><span>{s}</span></li>
          ))}
        </ol>
      )}
      {ask.command && <pre className="overflow-x-auto rounded-sm border border-line bg-bg p-2.5 font-mono text-xs text-ink">{ask.command}</pre>}

      {ask.kind === "confirm" && (
        <button disabled={locked} onClick={() => send("now.done", {})} className={`${btn} w-full bg-warn text-bg`}>
          {ask.confirm_label || "Done, next step"}
        </button>
      )}

      {ask.kind === "choice" && (
        <div className="flex flex-wrap gap-2">
          {(ask.options || []).map((o) => (
            <button key={o} disabled={locked} onClick={() => send("now.choice", { choice: o })} className={`${btn} border border-line bg-raised text-ink hover:border-muted`}>{o}</button>
          ))}
        </div>
      )}

      {ask.kind === "result" && (
        <form className="space-y-2.5" onSubmit={(e) => { e.preventDefault(); send("now.result", { outcome, evidence, note }); }}>
          <div role="radiogroup" aria-label="Outcome" className="grid grid-cols-3 gap-2">
            {[["pass", "Pass", "border-ok text-ok"], ["fail", "Fail", "border-bad text-bad"], ["skipped", "Skipped", "border-muted text-ink"]].map(([v, l, tone]) => (
              <button type="button" key={v} role="radio" aria-checked={outcome === v} onClick={() => setOutcome(v)}
                className={`rounded-sm border px-2 py-1.5 text-sm ${outcome === v ? `${tone} bg-raised` : "border-line text-muted hover:text-ink"}`}>{l}</button>
            ))}
          </div>
          <textarea value={evidence} onChange={(e) => setEvidence(e.target.value)} rows={3} placeholder="Evidence: paste output, a link, or what you saw" className={`${field} font-mono text-xs`} />
          <input value={note} onChange={(e) => setNote(e.target.value)} placeholder={outcome === "pass" || !outcome ? "Note (optional)" : "Note (required for fail or skipped)"} className={field} />
          <button type="submit" disabled={locked || !outcome || noteNeeded} className={`${btn} w-full bg-warn text-bg`}>Record result</button>
        </form>
      )}

      {ask.kind === "gate" && (
        <div className="space-y-2.5">
          <input value={note} onChange={(e) => setNote(e.target.value)} placeholder="Note (optional)" className={field} />
          <div className="grid grid-cols-2 gap-2">
            <button disabled={locked} onClick={() => send("now.gate", { decision: "approve", note })} className={`${btn} bg-warn text-bg`}>{ask.approve_label || "Approve"}</button>
            <button disabled={locked} onClick={() => send("now.gate", { decision: "reject", note })} className={`${btn} border border-line text-ink hover:border-muted`}>{ask.reject_label || "Hold"}</button>
          </div>
        </div>
      )}
    </div>
  );
}

function MessageBox() {
  const { emit, canAct } = useHub();
  const [msg, setMsg] = useState("");
  return (
    <form className="flex gap-2" onSubmit={async (e) => { e.preventDefault(); if (msg.trim() && (await emit("now.message", { text: msg.trim() }))) setMsg(""); }}>
      <input value={msg} onChange={(e) => setMsg(e.target.value)} disabled={!canAct} placeholder={canAct ? "Tell the agent something" : "Agent offline"}
        className="min-w-0 flex-1 rounded-sm border border-line bg-bg px-2.5 py-2 text-sm text-ink placeholder:text-faint focus:border-muted focus:outline-none disabled:opacity-50" />
      <button type="submit" disabled={!canAct || !msg.trim()} className="rounded-sm border border-line px-3 text-sm text-ink hover:border-muted disabled:opacity-40">Send</button>
    </form>
  );
}

function NowNext({ now }: { now: number }) {
  const { get } = useHub();
  const n = (get("now") || {}) as { agent?: string; next?: string; turn?: Turn; since?: string; ask?: Ask; waiting_on?: string; last?: string };
  const yours = n.turn === "you" && n.ask;
  const turnLabel = n.turn === "you" ? "Your turn" : n.turn === "external" ? "Waiting on others" : "Agent working";
  return (
    <section aria-live="polite" className={`rounded-md border bg-surface ${yours ? "border-warn/60" : "border-line"}`}>
      <header className={`flex items-center justify-between gap-3 border-b px-4 py-3 ${yours ? "border-warn/40 bg-warn/10" : "border-line"}`}>
        <div className="flex items-center gap-2">
          <Icon name={n.turn === "you" ? "hand" : n.turn === "external" ? "eye" : "running"} className={n.turn === "you" ? "text-warn" : "text-info"} />
          <h2 className={`text-sm font-semibold ${yours ? "text-warn" : "text-ink"}`}>{turnLabel}</h2>
        </div>
        <span className="text-xs text-muted">since {ago(n.since, now)}</span>
      </header>
      <div className="space-y-4 p-4">
        {yours ? (
          <div>
            <h3 className="text-base font-semibold leading-snug text-ink">{n.ask!.title}</h3>
            {n.ask!.detail && <p className="mt-1 whitespace-pre-wrap text-sm text-muted">{n.ask!.detail}</p>}
            <div className="mt-3"><AskForm ask={n.ask!} /></div>
          </div>
        ) : (
          <div>
            <h3 className="text-base font-semibold leading-snug text-ink">{n.agent || "Nothing running"}</h3>
            {n.waiting_on && <p className="mt-1 text-sm text-muted">Waiting on {n.waiting_on}</p>}
            <p className="mt-2 text-sm text-muted">Nothing for you right now.</p>
          </div>
        )}
        <dl className="space-y-2 border-t border-line pt-3 text-sm">
          {yours && n.agent && (<div><dt className="text-xs text-muted">Agent is doing</dt><dd className="text-ink">{n.agent}</dd></div>)}
          <div><dt className="text-xs text-muted">Next</dt><dd className="text-ink">{n.next || "—"}</dd></div>
          {n.last && (<div><dt className="text-xs text-muted">Last recorded</dt><dd className="text-muted">{n.last}</dd></div>)}
        </dl>
        <MessageBox />
      </div>
    </section>
  );
}


type PlanItem = { id: string; label: string; owner?: Turn; status: Status; detail?: string; at?: string; task?: string };
type Phase = { id: string; label: string; when?: string; items: PlanItem[] };

function Plan() {
  const { get } = useHub();
  const phases = (get("plan") || []) as Phase[];
  const current = get("release.phase") as string | undefined;
  const [tab, setTab] = useState<string | undefined>(undefined);
  useEffect(() => { setTab(undefined); }, [current]);
  const active = tab || current || phases[0]?.id;
  const ph = phases.find((p) => p.id === active);
  const ownerLabel: Record<string, string> = { agent: "Agent", you: "You", external: "Others" };
  return (
    <Card eyebrow="Plan" title="Release phases">
      <div role="tablist" className="mb-4 grid gap-px overflow-hidden rounded-sm border border-line bg-line" aria-label="Phases">
        <div className="grid grid-flow-col auto-cols-fr gap-px">
          {phases.map((p) => {
            const d = p.items.filter((i) => i.status === "done").length;
            const bad = p.items.some((i) => i.status === "failed" || i.status === "missing");
            const wait = p.items.some((i) => i.status === "waiting");
            return (
              <button key={p.id} role="tab" aria-selected={p.id === active} onClick={() => setTab(p.id)}
                className={`bg-surface px-3 py-2 text-left transition-colors duration-150 ${p.id === active ? "bg-raised" : "hover:bg-raised"}`}>
                <div className="flex items-center gap-1.5">
                  {p.id === current && <span className="h-1.5 w-1.5 rounded-full bg-info" />}
                  <span className="text-sm font-semibold text-ink">{p.label}</span>
                </div>
                <div className="mt-0.5 flex items-center gap-2 text-xs text-muted">
                  <span className="font-mono">{d}/{p.items.length}</span>
                  {p.when && <span className="truncate">{p.when}</span>}
                  {bad && <span className="text-bad">issue</span>}
                  {!bad && wait && <span className="text-warn">needs you</span>}
                </div>
              </button>
            );
          })}
        </div>
      </div>
      {!ph ? <EmptyNote>No plan yet.</EmptyNote> : ph.items.length === 0 ? <EmptyNote>Nothing planned for this phase yet.</EmptyNote> : (
        <ol className="divide-y divide-line">
          {ph.items.map((i, idx, items) => {
            const firstRunning = items.findIndex((x) => x.status === "running");
            const s = STATUS[i.status] || STATUS.pending;
            return (
              <li key={i.id} className="flex items-start gap-3 py-2.5">
                <span className="w-5 pt-0.5 font-mono text-xs text-muted">{idx + 1}</span>
                <Icon name={s.icon} live={ph.id === current && idx === firstRunning} className={`mt-0.5 ${s.text}`} />
                <div className="min-w-0 flex-1">
                  <div className={`text-sm ${i.status === "done" || i.status === "skipped" ? "text-muted" : "text-ink"}`}>{i.label}</div>
                  {i.detail && <div className="mt-0.5 text-xs text-muted">{i.detail}</div>}
                </div>
                <div className="flex shrink-0 flex-col items-end gap-1 text-xs">
                  {i.owner && <span className={i.owner === "you" ? "text-warn" : "text-muted"}>{ownerLabel[i.owner]}</span>}
                  {i.task && <span className="font-mono text-faint">{i.task}</span>}
                </div>
              </li>
            );
          })}
        </ol>
      )}
    </Card>
  );
}


type Monitor = { id: string; label: string; source?: string; status: Status; value?: string; expect?: string; checked?: string; interval_s?: number; note?: string; href?: string };
type Signal = { at?: string; source?: string; text: string; href?: string; flag?: boolean };

function Monitoring({ now }: { now: number }) {
  const { get } = useHub();
  const monitors = (get("monitors") || []) as Monitor[];
  const signals = (get("signals") || []) as Signal[];
  return (
    <Card eyebrow="Monitoring" title="Watchers and signals" aside={<span className="font-mono">{monitors.length} watching</span>}>
      {monitors.length === 0 ? <EmptyNote>No watchers running.</EmptyNote> : (
        <ul className="space-y-2">
          {monitors.map((m) => {
            const checked = toMs(m.checked);
            const stale = checked !== undefined && m.interval_s ? now - checked > m.interval_s * 2000 : false;
            return (
              <li key={m.id} className={`rounded-sm border px-3 py-2.5 ${m.status === "running" || m.status === "done" ? "border-line" : (STATUS[m.status] || STATUS.pending).tint}`}>
                <div className="flex items-start justify-between gap-2">
                  <div className="min-w-0">
                    <Ext href={m.href} className="text-sm text-ink">{m.label}</Ext>
                    {m.source && <div className="font-mono text-xs text-muted">{m.source}</div>}
                  </div>
                  {m.status === "running" ? (
                    <span className="inline-flex items-center gap-1.5 text-xs text-muted"><span className="h-1.5 w-1.5 rounded-full bg-info" />Watching</span>
                  ) : <Pill status={m.status} label={m.status === "waiting" ? "Needs you" : undefined} />}
                </div>
                {(m.value || m.expect) && (
                  <div className="mt-1.5 flex flex-wrap gap-x-3 text-xs">
                    {m.value && <span className="font-mono text-ink">{m.value}</span>}
                    {m.expect && <span className="text-muted">expect {m.expect}</span>}
                  </div>
                )}
                {m.note && <p className="mt-1 text-xs text-muted">{m.note}</p>}
                <div className={`mt-1.5 text-xs ${stale ? "text-bad" : "text-faint"}`}>
                  {checked !== undefined ? `checked ${ago(m.checked, now)}` : "not checked yet"}
                  {m.interval_s ? ` · every ${m.interval_s >= 60 ? `${Math.round(m.interval_s / 60)}m` : `${m.interval_s}s`}` : ""}
                  {stale ? " · stale" : ""}
                </div>
              </li>
            );
          })}
        </ul>
      )}
      <div className="mt-5">
        <SectionLabel>Outside signals</SectionLabel>
        {signals.length === 0 ? <div className="mt-2"><EmptyNote>Nothing from the channel yet.</EmptyNote></div> : (
          <ul className="mt-2 space-y-2">
            {signals.map((s, i) => (
              <li key={i} className={`border-l-2 pl-3 text-xs ${s.flag ? "border-info" : "border-line"}`}>
                <div className="flex items-center gap-2 text-muted">
                  {s.flag && <span className="inline-flex items-center gap-1 text-info"><Icon name="alert" />Affects your work</span>}
                  <span>{s.source}</span><span className="text-faint">{ago(s.at, now)}</span>
                </div>
                <Ext href={s.href} className="text-ink">{s.text}</Ext>
              </li>
            ))}
          </ul>
        )}
      </div>
    </Card>
  );
}


function Timeline({ now }: { now: number }) {
  const { get, events } = useHub();
  const entries = (get("timeline") || []) as { at: string; actor: Turn; text: string; tone?: string }[];
  const [filter, setFilter] = useState<string>("all");
  const human = (events || []).filter((e: any) => e.source === "user" && String(e.type).startsWith("now.")).map((e: any) => ({
    at: e.ts, actor: "you" as Turn,
    text: e.type === "now.message" ? `Message: ${e.payload?.text}` : e.type === "now.result" ? `Result for ${e.payload?.ask}: ${e.payload?.outcome}${e.payload?.note ? ` (${e.payload.note})` : ""}` : e.type === "now.gate" ? `${e.payload?.decision === "approve" ? "Approved" : "Held"} ${e.payload?.ask}` : e.type === "now.choice" ? `Chose "${e.payload?.choice}" for ${e.payload?.ask}` : `Done: ${e.payload?.ask}`,
  }));
  const rows = [...entries, ...human].sort((a, b) => (toMs(b.at) || 0) - (toMs(a.at) || 0)).filter((r) => filter === "all" || r.actor === filter);
  const actorTone: Record<string, string> = { agent: "text-info", you: "text-warn", external: "text-muted" };
  return (
    <Card eyebrow="Record" title="Timeline" aside={
      <div className="flex gap-1">
        {["all", "agent", "you", "external"].map((f) => (
          <button key={f} onClick={() => setFilter(f)} className={`rounded-sm px-2 py-0.5 ${filter === f ? "bg-raised text-ink" : "text-muted hover:text-ink"}`}>{f}</button>
        ))}
      </div>
    }>
      {rows.length === 0 ? <EmptyNote>No entries yet.</EmptyNote> : (
        <ol className="divide-y divide-line">
          {rows.slice(0, 200).map((r, i) => (
            <li key={i} className="grid grid-cols-12 gap-3 py-2 text-sm">
              <span className="col-span-3 font-mono text-xs text-muted sm:col-span-2">{new Date(toMs(r.at) || 0).toLocaleString([], { month: "numeric", day: "numeric", hour: "numeric", minute: "2-digit" })}</span>
              <span className={`col-span-2 text-xs sm:col-span-1 ${actorTone[r.actor] || "text-muted"}`}>{r.actor}</span>
              <span className={`col-span-7 sm:col-span-9 ${(r as any).tone === "bad" ? "text-bad" : "text-ink"}`}>{r.text}</span>
            </li>
          ))}
        </ol>
      )}
      <p className="mt-3 text-xs text-faint">{ago(rows[0]?.at, now) !== "—" ? `Latest ${ago(rows[0]?.at, now)}` : ""}</p>
    </Card>
  );
}

export default function View() {
  const { get } = useHub();
  const now = useNow();
  const name = get("release.name") as string | undefined;
  const turn = get("now.turn") as Turn | undefined;
  useEffect(() => {
    if (typeof document !== "undefined") document.title = `${turn === "you" ? "Your turn · " : ""}${name || "Release"}`;
  }, [turn, name]);
  return (
    <div data-dj-theme="stone" className="min-h-screen bg-bg font-body text-ink tabular-nums">
      <Header now={now} />
      <main className="mx-auto grid max-w-[1600px] grid-cols-1 gap-4 px-4 py-4 lg:grid-cols-12">
        <div className="lg:col-span-8"><WorkItems /></div>
        <div className="lg:col-span-4"><div className="lg:sticky lg:top-28"><NowNext now={now} /></div></div>
        <div className="lg:col-span-8"><Plan /></div>
        <div className="lg:col-span-4"><Monitoring now={now} /></div>
        <div className="lg:col-span-12"><Timeline now={now} /></div>
      </main>
    </div>
  );
}
