// Fails when a port is opened to an address. Here, whatever may connect is named by its security group, so
// nothing can be opened to the internet by mistake. Trivy doesn't cover this: it only notices SSH and remote
// desktop, not a database.
import { globSync, readFileSync } from 'node:fs';

const files = globSync('**/*.tf', { exclude: (name) => ['node_modules', '.terraform', 'local'].includes(name) });
const problems: string[] = [];
let rules = 0;

for (const file of files) {
  const text = readFileSync(file, 'utf8').replaceAll('\r\n', '\n');
  // `terraform fmt` puts the last brace of a resource at the start of a line, and only that one.
  for (const [, type = '', name = '', body = ''] of text.matchAll(/^resource "(\w+)" "(\w+)" \{\n([\s\S]*?)^\}/gm)) {
    const complain = (problem: string) => problems.push(`${file}: ${type}.${name} ${problem}`);
    if (type === 'aws_vpc_security_group_ingress_rule') {
      rules += 1;
      if (!/^\s*referenced_security_group_id\s*=/m.test(body))
        complain('lets in an address instead of a security group.');
      if (/^\s*(cidr_ipv4|cidr_ipv6|prefix_list_id)\s*=/m.test(body)) complain('lets in an address.');
    }
    if (type === 'aws_security_group_rule')
      complain('is the old way to write a rule. Use aws_vpc_security_group_ingress_rule.');
    if (/^aws_(default_)?security_group$/.test(type) && /^\s*(dynamic\s+"ingress"|ingress\s*[={])/m.test(body)) {
      complain('has a rule inside it. Write it as an aws_vpc_security_group_ingress_rule, so it gets checked.');
    }
  }
}

for (const problem of problems) console.error(problem);
if (problems.length === 0) console.log(`${rules} rules let something in, all of them by name.`);
process.exit(problems.length === 0 ? 0 : 1);
