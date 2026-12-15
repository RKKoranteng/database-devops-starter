// Deploys schema changes (schema/changelog.yaml) to one environment's database with Liquibase.
// Separate from provision-vm.Jenkinsfile, so schema changes ship without rebuilding servers.
//
// "Build with Parameters" asks for the environment (dev, test or prod), then:
//   1. checks the tools are installed: Liquibase, its Postgres driver, and Git Bash
//   2. checks the changes, two at once, before anything touches the environment's database:
//        Lint SQL                     policy and risk checks on every schema file (pipelines/lint)
//        Test on throwaway database   apply, roll back, re-apply and unit-test every changeset on a
//                                     scratch database on the dev server, then drop it
//                                     (pipelines/deploy-test/test-on-scratch-db.ps1)
//   3. shows which changesets haven't been applied yet
//   4. writes the SQL that will run to pending-changes.sql, saved with the build
//   5. prod only: waits for someone to approve, after reading that SQL
//   6. applies the pending changesets
//   7. shows the database's change history
//
// The server, database and owner come from infra/database/inventories/<environment>/, the same
// settings Ansible used, so run the provision-vm job for an environment first. The throwaway
// database always goes on the dev server (CHECK_ENV), so testing never touches test or prod.
//
// Needs on the Jenkins machine:
//   Liquibase (https://www.liquibase.com/download; the Windows installer includes Java), plus the
//   Postgres JDBC driver jar in its lib folder: Liquibase 5 doesn't include database drivers.
//   Git for Windows, for Git Bash: the lint scripts are bash and awk.
// Jenkins credentials, the same ones provision-vm uses:
//   postgres-<env>-owner-password     Secret text: password for the database owner role
//   vm-ssh-key                        SSH Username with private key: logs in to the VMs
pipeline {
    agent any

    parameters {
        choice(
            name: 'ENVIRONMENT',
            choices: ['dev', 'test', 'prod'],
            description: 'Environment to deploy schema changes to.'
        )
    }

    options {
        // One deploy at a time, so two builds never apply changes to the same database together.
        disableConcurrentBuilds()
    }

    environment {
        // The chosen environment, for the PowerShell steps. Taken from params rather than read as
        // $env:ENVIRONMENT, which Jenkins only sets when the build is started with parameters.
        TARGET_ENV = "${params.ENVIRONMENT}"
        // The environment whose server hosts the throwaway test database.
        CHECK_ENV = 'dev'
        // Git Bash, for the lint scripts.
        BASH = 'C:\\Program Files\\Git\\bin\\bash.exe'
    }

    stages {
        stage('1. Check tools') {
            steps {
                powershell '''
                    $liquibase = (Get-Command liquibase -ErrorAction SilentlyContinue).Source
                    if (-not $liquibase) { $liquibase = "C:\\Program Files\\liquibase\\liquibase.bat" }
                    if (-not (Test-Path $liquibase)) {
                        Write-Error "Liquibase is not installed on this Jenkins machine. Install it from https://www.liquibase.com/download"
                        exit 1
                    }
                    # Liquibase 5 doesn't include database drivers. It loads any jar in its lib folder.
                    $lib = Join-Path (Split-Path $liquibase) "lib"
                    if (-not (Get-ChildItem $lib -Filter "postgresql-*.jar" -ErrorAction SilentlyContinue)) {
                        Write-Error "The Postgres JDBC driver is missing. Put postgresql-<version>.jar from https://jdbc.postgresql.org in $lib"
                        exit 1
                    }
                    if (-not (Test-Path $env:BASH)) {
                        Write-Error "Git Bash not found at $env:BASH. Install Git for Windows, or change BASH in this Jenkinsfile."
                        exit 1
                    }
                    & $liquibase --version
                    exit $LASTEXITCODE
                '''
            }
        }

        stage('2. Checks') {
            parallel {
                stage('Lint SQL') {
                    steps {
                        // Self-test, then every schema file (pipelines/lint/lint-all.sh).
                        // Squawk isn't installed here, so only the built-in rules run (SKIP_SQUAWK).
                        powershell '''
                            $env:SKIP_SQUAWK = "1"
                            & $env:BASH pipelines/lint/lint-all.sh
                            exit $LASTEXITCODE
                        '''
                    }
                }
                stage('Test on throwaway database') {
                    steps {
                        withCredentials([
                            sshUserPrivateKey(credentialsId: 'vm-ssh-key', keyFileVariable: 'SSH_KEY', usernameVariable: 'SSH_USER'),
                            string(credentialsId: "postgres-${env.CHECK_ENV}-owner-password", variable: 'DB_OWNER_PASSWORD')
                        ]) {
                            powershell '''
                                ./pipelines/deploy-test/test-on-scratch-db.ps1 -Environment $env:CHECK_ENV -SshUser $env:SSH_USER -SshKey $env:SSH_KEY
                                exit $LASTEXITCODE
                            '''
                        }
                    }
                }
            }
        }

        stage('3. Show pending changes') {
            steps {
                withCredentials([string(credentialsId: "postgres-${params.ENVIRONMENT}-owner-password", variable: 'DB_OWNER_PASSWORD')]) {
                    powershell './schema/liquibase.ps1 $env:TARGET_ENV status --verbose; exit $LASTEXITCODE'
                }
            }
        }

        stage('4. Preview SQL') {
            steps {
                withCredentials([string(credentialsId: "postgres-${params.ENVIRONMENT}-owner-password", variable: 'DB_OWNER_PASSWORD')]) {
                    powershell '''
                        ./schema/liquibase.ps1 $env:TARGET_ENV update-sql --output-file="$env:WORKSPACE\\pending-changes.sql"
                        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
                        Get-Content "$env:WORKSPACE\\pending-changes.sql"
                    '''
                }
                archiveArtifacts artifacts: 'pending-changes.sql', allowEmptyArchive: true
            }
        }

        stage('5. Approve prod deploy') {
            when {
                expression { params.ENVIRONMENT == 'prod' }
            }
            steps {
                input message: 'Apply these changes to prod? The SQL is in stage 4 and in pending-changes.sql under Build Artifacts.',
                      ok: 'Deploy to prod'
            }
        }

        stage('6. Update') {
            steps {
                withCredentials([string(credentialsId: "postgres-${params.ENVIRONMENT}-owner-password", variable: 'DB_OWNER_PASSWORD')]) {
                    powershell './schema/liquibase.ps1 $env:TARGET_ENV update; exit $LASTEXITCODE'
                }
            }
        }

        stage('7. Show history') {
            steps {
                withCredentials([string(credentialsId: "postgres-${params.ENVIRONMENT}-owner-password", variable: 'DB_OWNER_PASSWORD')]) {
                    powershell './schema/liquibase.ps1 $env:TARGET_ENV history; exit $LASTEXITCODE'
                }
            }
        }
    }

    post {
        always {
            echo "Environment: ${params.ENVIRONMENT}"
        }
    }
}
