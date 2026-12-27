// How much attention a change needs. The first rule that fits a file decides, from top to bottom, and the
// pull request takes the level of its riskiest file. A file no rule fits counts as high.
//
//   low      nothing to read
//   normal   the summary is enough
//   high     somebody reads the lines
//
// Nearly everything here is high: a few lines can open a door, delete data or run up a bill.
import { type Change, type LineRule, type Rule, addsPackagesOrCommands, removesTests } from './risk.ts';

const everyLine = (pattern: RegExp) => (change: Change) => change.lines.every((line) => pattern.test(line.text));
const someRemoved = (pattern: RegExp) => (change: Change) =>
  change.status === 'deleted' || change.lines.some((line) => line.side === 'L' && pattern.test(line.text));
const onlyAdds = (change: Change) => change.lines.every((line) => line.side === 'R');

export const rules: Rule[] = [
  { level: 'high', files: ['scripts/*.test.ts'], when: removesTests, what: 'removed tests' },
  { level: 'low', files: ['scripts/*.test.ts'], when: onlyAdds, what: 'new tests' },
  {
    level: 'high',
    files: ['**/*.tftest.hcl'],
    when: someRemoved(/^\s*(run|assert|condition)\b/),
    what: 'removed promises',
  },
  { level: 'low', files: ['**/*.tftest.hcl'], when: onlyAdds, what: 'new promises' },

  // One line here can publish a file, leave one out, or hide its changes from a pull request.
  { level: 'high', files: ['**/.gitignore', '**/.gitattributes'], what: 'which files get committed and shown' },

  // The checks can't be loosened without somebody looking.
  {
    level: 'high',
    files: ['.github/**', 'scripts/**', '.secretlint*', '**/.trivyignore*'],
    what: 'the checks themselves',
  },
  // An exception to a security rule is a comment, so this comes before the rule about comments.
  {
    level: 'high',
    files: ['**/*.tf'],
    when: (change) => change.lines.some((line) => /trivy:ignore/.test(line.text)),
    what: 'an exception to a security rule',
  },
  { level: 'low', files: ['**/*.tf', '**/*.tfvars'], when: everyLine(/^\s*(#.*)?$/), what: 'comments' },
  { level: 'high', files: ['**/*.tf', '**/*.tfvars'], what: 'what exists in AWS' },
  { level: 'high', files: ['package.json'], when: addsPackagesOrCommands, what: 'a new package or command' },
  { level: 'high', files: ['pnpm-workspace.yaml', '.node-version'], what: 'how the checks are built' },

  { level: 'low', files: ['**/*.md', 'LICENSE'], what: 'documentation' },
  { level: 'low', files: ['.prettier*'], what: 'editor and formatting settings' },

  { level: 'normal', files: ['**/.terraform.lock.hcl'], what: 'provider versions', generated: true },
  { level: 'normal', files: ['package.json', 'pnpm-lock.yaml'], what: 'package versions', generated: true },
  { level: 'normal', files: ['scripts/*.test.ts', '**/*.tftest.hcl'], what: 'changed tests' },
];

// Every line of a .tf file is already read, so nothing needs singling out.
export const lineRules: LineRule[] = [];
