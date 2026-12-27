/** What `pnpm verify` runs. Each one is an ordinary command, so any of them can also be run alone. */
export type Check = {
  name: string;
  command: string;
  env?: Record<string, string>;
  /** Shown beside the result: what to look for in the output, and how to say it. */
  detail?: [find: RegExp, say: string];
};

export const checks: Check[] = [
  { name: 'Formatting', command: 'terraform fmt -check -recursive && prettier --check . --log-level warn' },
  { name: 'Valid', command: 'node scripts/terraform.ts validate', detail: [/(\d+) folders are fine/, '$1 folders'] },
  // On a pretend AWS: no account, no keys, nothing created.
  { name: 'Promises', command: 'node scripts/terraform.ts test', detail: [/(\d+) folders are fine/, '$1 folders'] },
  // Known mistakes, like a public bucket or an unencrypted disk. Exceptions are written next to the line, with a reason.
  {
    name: 'Security',
    command: 'trivy config . --quiet --exit-code 1 --severity MEDIUM,HIGH,CRITICAL --skip-dirs "**/.terraform"',
  },
  { name: 'Open ports', command: 'node scripts/open-ports.ts', detail: [/(\d+) rules let/, '$1 rules'] },
  { name: 'Risk rules', command: 'node --test "scripts/*.test.ts"', detail: [/pass (\d+)/, '$1 tests'] },
  { name: 'Secrets', command: 'secretlint "**/*" --maskSecrets' },
];
