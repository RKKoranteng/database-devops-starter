# Changelog

All notable changes to this project are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Calendar Versioning](https://calver.org/) (YYYY.MM.DD).

## [Unreleased]

## [2026.12.15]

### Added
- `ROADMAP.md` to capture features to work on for future release
- automatic server setup : a jenkins job called "Provision On-prem PostgreSQL" builds a database server from scratch
    - you pick the environment (dev, test or prod) when you start the job
    - it creates an ubuntu virtual machine in virtualbox using terraform
    - it then installs and configures postgres on that machine using ansible
    - when everything succeeds, it automatically starts the schema deploy job
- each environment has its own settings (server name, memory and connection limits, database name and owner), kept in one place per environment
- the database server only accepts the application user, only on the application database, and only from the local network
- the database owner's password is stored in jenkins, never written in the code
- automatic schema deploy : a jenkins job called "Deploy PostgreSQL Schema" creates the tables, indexes, views, procedures and triggers with liquibase
    - shows which changes are waiting to be applied before applying them
    - saves the exact sql it is about to run, so you can review it
    - prod deploys wait for someone to approve them
    - shows the history of applied changes at the end
- safety checks before every deploy, run side by side :
    - sql lint : checks every schema file for risky or rule-breaking changes
    - test on a throwaway database : applies the changes to a temporary copy, undoes them, applies them again and runs the unit tests. the temporary database is always deleted afterwards
- helper scripts to run terraform and liquibase by hand for one environment (`tf.ps1`, `liquibase.ps1`)

### Changed
- reorganized the folders so each part has a clear home :
    - `infra/servers/` : building the servers
    - `infra/database/` : installing postgres
    - `schema/` : the database objects
    - `pipelines/` : the jenkins jobs and their checks
- renamed `schema/tests` to `schema/unit-test`, and `pipelines/test` to `pipelines/deploy-test`, so the names say what they hold
- moved the sql lint and unit tests out of the archive and back into use
- the database owner is now set per environment (`postgresadmin` for dev, `app_user` for test and prod)
- updated the money columns to a different precision
- re-running the setup no longer changes anything that is already correct, such as the owner's password
- moved the old github actions workflows into `archive/workflows/`, since jenkins now does their job
- readme folder tree updated for the new layout

### Fixed
- the virtual machine can now get a network address (switched to a single bridged network connection)
- switched to an ubuntu image that includes the virtualbox tools the setup needs
- terraform no longer reports a change on every run because of how memory size was written
- passwords sent from windows no longer get a hidden extra character that broke logging in
- files that run on linux keep linux line endings, even when jenkins checks them out on windows
- removed a stray file that was created by mistake during testing
- removed trailing spaces