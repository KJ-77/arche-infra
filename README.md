# arche-infra

**Arche** (ἀρχή, "ar-KAY") is Greek for the beginning: the first thing everything else comes from.

The infrastructure half of Arche, a starting point for small production apps on AWS. Terraform builds a staging and a production environment that share one small Postgres server, for about **$17 a month** together.

```
 Browser ──▶ web app
    │
    └──▶ API Gateway ── checks the Cognito token ──▶ api function ─────┐
                                                                       │  private network:
 GitHub Actions ── no stored keys ──▶ migrator function ───────────────┤  nothing gets in
 (after a merge, or the Release button)                                ▼
                                                              one Postgres server
                                                        arche_staging │ arche_production
```

## What's in each folder

| Folder                  | What it makes                                                                                           | How often it changes |
| ----------------------- | ------------------------------------------------------------------------------------------------------- | -------------------- |
| `project`               | Nothing. The one file to fill in: name, region, account, who may deploy                                 | Once                 |
| `_bootstrap`            | The bucket for Terraform's state, GitHub's way in, a cost alert                                         | Once per account     |
| `shared`                | What both environments use: the private network, the Postgres server, and the bastion while it's on     | Rarely               |
| `staging`, `production` | One environment each                                                                                    | Now and then         |
| `modules`               | What those three are made of: `foundation` for `shared`, `environment` for the other two, and `bastion` | Now and then         |

Terraform makes the functions. Releases bring their code, from the API's repo. So an apply never undoes a release, and a changed setting goes live with the next one.

## Setting up a new project

You need Terraform 1.15, the AWS CLI with a login for the project's account, Node 24 and pnpm.

1. Fill in `project/outputs.tf`, and put the account number in every `backend.tf`.
2. In `_bootstrap`, run `terraform init`, then `terraform plan -out=first.tfplan` and `terraform apply first.tfplan`. Uncomment its `backend.tf` and run `terraform init -migrate-state`.
3. Do the same (without the last step) in `shared`, then `staging`, then `production`.
4. `terraform output` in the last two shows what the API's and the web app's repos need to know.

## Looking at the data

The database can't be reached from the internet. To open it in DBeaver, pgAdmin or Drizzle Studio:

1. Set `bastion = true` in `shared/terraform.tfvars`, then plan and apply. It costs about $4 a month while it's on.
2. In `shared`, `terraform output -raw database_tunnel` prints a command. Run it and leave it running.
3. Connect to `localhost`, port `5433`, with SSL set to `require`:

   |          | Staging                | Production                |
   | -------- | ---------------------- | ------------------------- |
   | Database | `arche_staging`        | `arche_production`        |
   | User     | `arche_staging_reader` | `arche_production_reader` |

   ```sh
   aws ssm get-parameter --name /arche/staging/database/reader-password --with-decryption --query Parameter.Value --output text
   ```

4. Turn the bastion off again when you're done.

The reader can look at everything and change nothing. To change data in staging by hand, use `arche_staging_owner` and its password instead.

## Checks

`pnpm verify` runs everything at once, on your machine and on every pull request. None of it touches AWS:

- **Formatting** and **Valid**: `terraform fmt` and `terraform validate`, in every folder.
- **Promises**: `terraform test` against a pretend AWS. For example, the API can read its own database password and no other, and only one workflow on `main` can deploy.
- **Security**: Trivy looks for known mistakes. An exception is a comment next to the line, with its reason.
- **Open ports**: nothing may be opened to an address, only to another security group.

It needs [Trivy](https://trivy.dev), and `pnpm providers` once, which downloads the Terraform providers.

## Hard to change later

- How people sign in (an email address). Cognito would need a new pool, and everybody would sign up again.
- The project's name, the region and the network's address range.
- The Postgres server is shared, so a major upgrade or a restore affects both environments.
