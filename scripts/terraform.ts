// Runs one Terraform command in every folder, and says which ones failed. None of these touch AWS.
//
//   node scripts/terraform.ts init       downloads the providers, without connecting to the real state
//   node scripts/terraform.ts validate   is every folder valid?
//   node scripts/terraform.ts test       do the folders keep their promises? On a pretend AWS
import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, globSync, mkdirSync } from 'node:fs';
import path from 'node:path';

const commands: Record<string, string[]> = {
  init: ['init', '-backend=false', '-input=false'],
  validate: ['validate'],
  test: ['test'],
};
const [action = ''] = process.argv.slice(2);
const command = commands[action];
if (!command) throw new Error(`Say which one: ${Object.keys(commands).join(', ')}.`);

// The folders that get applied, and the modules with tests of their own. The other modules are checked as part
// of whatever uses them.
const find = (pattern: string) =>
  globSync(pattern, { exclude: (name) => ['node_modules', '.terraform', 'local'].includes(name) });
const tested = find('**/tests/*.tftest.hcl').map((file) => path.dirname(path.dirname(file)));
const applied = find('**/backend.tf').map((file) => path.dirname(file));
const folders = [...new Set(action === 'test' ? tested : [...tested, ...applied])].sort();

// Every folder uses the same large AWS provider. It's downloaded once: kept in one place, and every new folder
// starts from the versions another one already has.
const downloads = process.env.TF_PLUGIN_CACHE_DIR ?? path.resolve('node_modules/.cache/terraform-providers');
mkdirSync(downloads, { recursive: true });
const lockOf = (folder: string) => path.join(folder, '.terraform.lock.hcl');

const failed: string[] = [];
for (const folder of folders) {
  if (action === 'init' && !existsSync(lockOf(folder))) {
    const other = folders.map(lockOf).find((lock) => existsSync(lock));
    if (other) copyFileSync(other, lockOf(folder));
  }
  const ready = action === 'init' || existsSync(path.join(folder, '.terraform'));
  const { status, stdout, stderr } = ready
    ? spawnSync('terraform', [`-chdir=${folder}`, ...command, '-no-color'], {
        encoding: 'utf8',
        env: { ...process.env, TF_PLUGIN_CACHE_DIR: downloads },
      })
    : { status: 1, stdout: '', stderr: 'Its providers are missing. Run `pnpm providers` first.' };
  const passed = /(\d+) passed/.exec(stdout)?.[0];
  console.log(`${status === 0 ? '✓' : '✗'} ${folder}${passed ? `  ${passed}` : ''}`);
  if (status !== 0) {
    failed.push(folder);
    console.log(`${stdout}\n${stderr}`.trim());
  }
}
console.log(failed.length === 0 ? `${folders.length} folders are fine.` : `Failed in: ${failed.join(', ')}.`);
process.exit(failed.length === 0 ? 0 : 1);
