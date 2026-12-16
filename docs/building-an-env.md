# Building an environment

The **Provision On-prem PostgreSQL** job ([provision-vm.Jenkinsfile](../pipelines/jenkins/provision-vm.Jenkinsfile)) builds one environment's database server. Start it with *Build with Parameters* and pick `dev`, `test` or `prod`. It:

1. Creates the Ubuntu VirtualBox VM with Terraform, from [infra/servers/](../infra/servers/)`<environment>/`.
1. Installs and configures Postgres on it with Ansible, using that environment's settings in [infra/database/inventories/](../infra/database/inventories/)`<environment>/` (server name, memory and connection limits, database name and owner).
1. Starts the schema deploy job for the same environment, only if everything above succeeded.

Running it again on an environment that's already built changes nothing that is already correct.

![jenkins-env-build](../assets/jenkins-env-build.png)