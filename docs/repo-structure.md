# Repository structure

```
database-devops-starter/
├── assets/                             # Images used in the docs
│   └── jenkins-pipeline-dashboard.png  # Screenshot of the Jenkins pipeline, shown in the README
├── docs/                               # Guides
│   ├── README.md                       # How to add, disable or change lint rules
│   └── repo-structure.md               # This file
├── infra/                              # Where the database runs
│   ├── servers/                        # Terraform: the Ubuntu VirtualBox VM for each environment
│   │   ├── dev/
│   │   ├── test/
│   │   ├── prod/
│   │   └── tf.ps1                      # Runs Terraform for one environment: .\infra\servers\tf.ps1 dev apply
│   └── database/                       # Ansible: installs and configures Postgres on those VMs
│       ├── inventories/                # One per environment (dev, test, prod): the server and its settings
│       ├── roles/postgres/             # The install and configuration steps, shared by every environment
│       ├── site.yml                    # The playbook: applies the postgres role
│       ├── run-playbook.sh             # Runs on the VM: installs Ansible, then runs the playbook
│       └── provision.ps1               # Copies the playbook to a VM and runs it there
├── pipelines/
│   ├── jenkins/
│   │   ├── provision-vm.Jenkinsfile    # Builds an environment's VM, installs Postgres, then starts the schema deploy
│   │   └── deploy-schema.Jenkinsfile   # Lints and tests the schema, then applies schema/changelog.yaml with Liquibase
│   ├── lint/                           # SQL lint rules, with sample changesets that prove each rule works
│   ├── deploy-test/                    # Deploy, roll back, redeploy and unit-test on a throwaway database
│   └── lib/                            # Shared helpers, such as finding an environment's database server
├── schema/                             # Liquibase: the database objects, one file per object
│   ├── tables/
│   ├── indexes/
│   ├── sequences/
│   ├── views/
│   ├── procedures/
│   ├── triggers/
│   ├── unit-test/                      # One test file per object, in the same folders as the objects
│   ├── changelog.yaml                  # Lists which files run, in order
│   └── liquibase.ps1                   # Runs Liquibase for one environment: .\schema\liquibase.ps1 dev status
├── .gitattributes                      # Keeps Unix line endings for files that run on the VMs
├── .gitignore                          # Files and folders Git should ignore
├── CHANGELOG.md                        # Release history and notes
├── LICENSE                             # MIT License
├── README.md                           # Project overview
└── ROADMAP.md                          # Planned work, roughly in priority order
```