// On macOS the Unity proof and draw check use LaunchServices in the background.
// ProofDevices supplies the inputs without focus. A timeout stops the waiting launcher,
// so stopBehind finds this run's player by its unique log path and stops its PID.
import type { SpawnSyncOptions, SpawnSyncReturns } from 'node:child_process';

type Spawn = (cmd: string, a: string[], opts?: SpawnSyncOptions) => SpawnSyncReturns<string>;

export const behind = (): boolean => process.platform === 'darwin' || process.env.SUBORNED_BEHIND === '1';

/** The command and arguments that start `bin` (inside `app`) with `args`: the binary itself, or behind through `open -g -n -W`. */
export function launchArgs(bin: string, app: string, args: string[]): [string, string[]] {
  return behind() ? ['open', ['-g', '-n', '-W', app, '--args', '-screen-fullscreen', '0', ...args]] : [bin, args];
}

/** After a behind launch that timed out or failed to wait: the player still running from this launch (by its -logFile path), killed by PID. The PIDs killed. */
export function stopBehind(args: string[], r: SpawnSyncReturns<string>, spawn: Spawn): string[] {
  if (!behind() || !(r.signal || r.error)) return [];
  const i = args.indexOf('-logFile'), log = i >= 0 ? args[i + 1] : undefined; if (!log) return [];
  const pids = String(spawn('pgrep', ['-f', log], { encoding: 'utf8' }).stdout ?? '').split('\n').map(s => s.trim()).filter(s => /^\d+$/.test(s) && Number(s) !== process.pid);
  for (const pid of pids) spawn('kill', [pid], { encoding: 'utf8' });
  return pids;
}
