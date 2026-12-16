# database-devops-starter

![jenkins-pipeline-dashboard](assets/jenkins-pipeline-dashboard.png)

A starter template for DBA teams who want to ship database changes the same way developers ship code: small, frequent, tested and automated. It provides Jenkins pipelines that build database servers and then lint, test and deploy schema changes to them, so DBAs can move from gatekeepers to enablers who help developers deliver faster and keep the user experience great. Upcoming features are listed in [ROADMAP.md](ROADMAP.md)

- [Repository structure](docs/repo-structure.md)
- [Building an environment](docs/building-an-env.md)
- [Schema changes](docs/schema-changes.md)
- [Setting up Jenkins](docs/setting-up-jenkins.md)
- [Sample objects](docs/sample-objects.md)
- [Schema lint rules](docs/schema-lint-rules.md)

## Quick start

### 1. Install the tools

On the development tools machine, install:

- [Jenkins](https://www.jenkins.io/download/), if on  Windows run as your own Windows user rather than LocalSystem, so it can find the tools below
- [VirtualBox](https://www.virtualbox.org/)
- [Terraform](https://developer.hashicorp.com/terraform/install)
- [Liquibase](https://www.liquibase.com/download)
- [Postgres JDBC driver](https://jdbc.postgresql.org/download/) jar copied into Liquibase's `lib` folder
- [Git](https://git-scm.com/download/), which includes Git Bash if on Windows

### 2. Make the repo yours

1. Fork or clone this repo.
2. In `infra/servers/dev/variables.tf`, set `bridge_adapter` to the name of your network card, as VirtualBox shows it.
3. In `infra/database/inventories/dev/group_vars/postgres.yml`, check the database name, owner and `allowed_cidrs` (the network allowed to connect).

### 3. Add Jenkins credentials

In Jenkins  → Manage Jenkins → Credentials, add:

| ID | Kind | What to enter |
|---|---|---|
| `vm-ssh-key` | SSH Username with private key | The user and key that log in to the VMs |
| `postgres-dev-owner-password` | Secret text | A password for the database owner |

Add one `postgres-<env>-owner-password` for each environment you use.

### 4. Create the two Jenkins jobs

Create two *Pipeline* jobs, set to "Pipeline script from SCM" and pointing at your repo:

| Job name | Script path |
|---|---|
| `Provision On-prem PostgreSQL` | `pipelines/jenkins/provision-vm.Jenkinsfile` |
| `Deploy PostgreSQL Schema` | `pipelines/jenkins/deploy-schema.Jenkinsfile` |

Use these exact names: the provisioning job starts the schema job by name.

### 5. Build dev

Run **Provision On-prem PostgreSQL** with *Build with Parameters* and choose `dev`. It:

1. creates the VM
2. installs Postgres
3. starts **Deploy PostgreSQL Schema**, which lints and tests the sample schema, then deploys it

When both jobs are green, dev is ready.

### 6. Ship a schema change

1. Add a SQL file under `schema/`, for example `schema/tables/payments.sql` (see [Adding a change](docs/schema-changes.md#adding-a-schema-change)).
2. List it in `schema/changelog.yaml`.
3. Add a test for it in `schema/unit-test/` (see [Writing tests](docs/schema-changes.md#writing-tests)).
4. Push, then run **Deploy PostgreSQL Schema** for `dev`.

The change is linted and tested on a throwaway database before it touches dev.

### 7. Add test and prod

1. Copy `infra/servers/dev/` to `test/` and `prod/`, and change `vm_name` in each.
2. Add the matching owner password credentials in Jenkins.
3. Run both jobs for each environment.

Prod deploys pause for approval before applying changes.