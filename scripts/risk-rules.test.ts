import assert from 'node:assert/strict';
import { it } from 'node:test';
import { lineRules, rules } from './risk-rules.ts';
import { type Level, assess } from './risk.ts';
import { type Versions, changed, json } from './test-helpers.ts';

const edited = { before: 'a', after: 'b' };
const cases: [name: string, level: Level, file: string, versions: Versions][] = [
  ['documentation', 'low', 'README.md', edited],
  ['a comment', 'low', 'shared/network.tf', { before: '# a\nx = 1', after: '# b\nx = 1' }],
  ['anything that exists in AWS', 'high', 'shared/network.tf', { before: 'x = 1', after: 'x = 2' }],
  ['a line with a comment behind it', 'high', 'shared/network.tf', { before: 'x = 1 # a', after: 'x = 2 # a' }],
  ['a deleted resource', 'high', 'modules/bastion/main.tf', { before: 'resource "x" "y" {}' }],
  ['a switch', 'high', 'shared/terraform.tfvars', { before: 'bastion = false', after: 'bastion = true' }],
  ['the project settings', 'high', 'project/outputs.tf', edited],
  [
    'a security rule that gets ignored',
    'high',
    'shared/network.tf',
    { before: 'x = 1', after: '#trivy:ignore:AWS-0001\nx = 1' },
  ],
  ['a new promise', 'low', 'shared/tests/a.tftest.hcl', { after: 'run "a" {\n}' }],
  [
    'a removed promise',
    'high',
    'shared/tests/a.tftest.hcl',
    { before: 'run "a" {\n}\nrun "b" {\n}', after: 'run "a" {\n}' },
  ],
  [
    'a loosened promise',
    'high',
    'shared/tests/a.tftest.hcl',
    { before: 'condition = a == 7', after: 'condition = a > 0' },
  ],
  ['provider versions', 'normal', 'shared/.terraform.lock.hcl', edited],
  ['a new package', 'high', 'package.json', { before: json({}), after: json({ dependencies: { a: '1.0.0' } }) }],
  ['which files stay out of the repo', 'high', '.gitignore', { before: '*.tfstate', after: '' }],
  ['which changes a pull request hides', 'high', '.gitattributes', { after: '*.tf -diff' }],
  ['the pipeline', 'high', '.github/workflows/checks.yml', edited],
  ['these rules', 'high', 'scripts/risk-rules.ts', edited],
  ['a file no rule knows', 'high', 'Dockerfile', { after: 'FROM node' }],
];

for (const [name, level, file, versions] of cases) {
  it(`is ${level} for ${name}`, () => {
    const { change, read } = changed(file, versions);
    assert.equal(assess(change, rules, lineRules, read).level, level);
  });
}
