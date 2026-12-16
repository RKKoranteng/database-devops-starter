# Setting up Jenkins

Install Jenkins on the a server (preferably a server that will contain all your development tools):

- Terraform and VirtualBox, for the provisioning job
- [Liquibase](https://www.liquibase.com/download), plus the [Postgres JDBC driver](https://jdbc.postgresql.org/download/) jar in Liquibase's `lib` folder. Liquibase 5 doesn't include database drivers
- Git for Windows, for Git Bash: the lint and test scripts are bash

Create two *Pipeline* jobs that read their script from this repo:

| Job name | Script path |
|---|---|
| `Provision On-prem PostgreSQL` | `pipelines/jenkins/provision-vm.Jenkinsfile` |
| `Deploy PostgreSQL Schema` | `pipelines/jenkins/deploy-schema.Jenkinsfile` |

Add these credentials in Jenkins → Manage Jenkins → Credentials:

| ID | Kind | Purpose |
|---|---|---|
| `vm-ssh-key` | SSH Username with private key | Logs in to the VMs |
| `postgres-<env>-owner-password` | Secret text, one per environment | Password for the database owner role |

To run Liquibase by hand against one environment, set `DB_OWNER_PASSWORD` and run `.\schema\liquibase.ps1 dev status`.