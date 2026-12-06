import { z } from 'zod';
import { TIE_KINDS } from '../../../contracts/people/people.rules.schema';

export const approaches = ['help', 'pay', 'pressure'] as const;
export const visit = z.object({
  method: z.enum(approaches),
  relationship: z.enum(TIE_KINDS),
  stay_seconds: z.number().finite().positive(),
  on_return: z.enum(['admit', 'withdraw']),
});
export type Visit = z.infer<typeof visit>;
type Values = Record<string, { v: number; unit: string }>;
const syntax = /^(\w+)\s+via\s+(\w+)\s+for\s+(\S+)\s*->\s*(keep meeting|close wicket)$/;

function visitSeconds(token: string, values: Values): number {
  if (token.startsWith('v:')) {
    const ref = values[token.slice(2)];
    return ref?.unit === 's' ? ref.v : NaN;
  }
  return /^\d+(?:\.\d+)?s$/.test(token) ? Number(token.slice(0, -1)) : NaN;
}

export function parseVisits(source: string, values: Values, file = 'arthur.rules'): Visit[] {
  const rules = new Map<Visit['method'], Visit>();
  for (const [index, raw] of source.split(/\r?\n/).entries()) {
    const line = raw.split('#', 1)[0]!.trim();
    if (!line) continue;
    const at = file + ':' + (index + 1);
    const words = syntax.exec(line.replace(/\s+/g, ' '));
    if (!words) throw new Error(at + ': expected “approach via relationship for duration -> keep meeting” or “close wicket”.');
    const [, approach, tie, duration, outcome] = words;
    const method = visit.shape.method.safeParse(approach);
    if (!method.success) throw new Error(at + ': unknown approach ' + approach);
    const relationship = visit.shape.relationship.safeParse(tie);
    if (!relationship.success) throw new Error(at + ': unknown relationship ' + tie);
    if (rules.has(method.data)) throw new Error(at + ': duplicate approach ' + approach);
    const seconds = visitSeconds(duration!, values);
    if (!visit.shape.stay_seconds.safeParse(seconds).success) throw new Error(at + ': expected positive seconds or a rulebook duration, found ' + duration);
    rules.set(method.data, { method: method.data, relationship: relationship.data, stay_seconds: seconds,
      on_return: outcome === 'keep meeting' ? 'admit' : 'withdraw' });
  }
  return approaches.map(name => {
    const rule = rules.get(name);
    if (!rule) throw new Error(file + ': missing approach ' + name);
    return rule;
  });
}

export function explainVisit(rule: Visit) {
  const opening = { help: 'Help Inez', pay: 'Pay Inez', pressure: 'Pressure Inez' }[rule.method];
  const end = rule.on_return === 'admit' ? 'honours the meeting' : 'closes the wicket';
  return `${opening} · requires the ${rule.relationship} tie. When Arthur reaches the café he stays ${rule.stay_seconds}s. On returning to Records he ${end}.`;
}
