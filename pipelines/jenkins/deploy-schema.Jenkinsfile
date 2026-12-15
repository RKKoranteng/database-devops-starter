// Deploys schema changes (schema/changelog.yaml) to one environment's database with Liquibase.
// Separate from provision-vm.Jenkinsfile, so schema changes ship without rebuilding servers.
//
// "Build with Parameters" asks for the environment (dev, test or prod), then:
//   1. checks Liquibase is installed
//   2. shows which changesets haven't been applied yet
//   3. writes the SQL that will run to pending-changes.sql, saved with the build
//   4. prod only: waits for someone to approve, after reading that SQL
//   5. applies the pending changesets
//   6. shows the database's change history
//
// The server, database and owner come from infra/database/inventories/<environment>/, the same
// settings Ansible used, so run the provision-vm job for an environment first.
//
// Needs Liquibase on the Jenkins machine (https://www.liquibase.com/download; the Windows installer
// includes Java), plus the Postgres JDBC driver jar in its lib folder: Liquibase 5 doesn't include
// database drivers. Uses the same credential as provision-vm:
//   postgres-<env>-owner-password     Secret text: password for the database owner role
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
    }

    stages {
        stage('1. Check Liquibase') {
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
                    & $liquibase --version
                    exit $LASTEXITCODE
                '''
            }
        }

        stage('2. Show pending changes') {
            steps {
                withCredentials([string(credentialsId: "postgres-${params.ENVIRONMENT}-owner-password", variable: 'DB_OWNER_PASSWORD')]) {
                    powershell './schema/liquibase.ps1 $env:TARGET_ENV status --verbose; exit $LASTEXITCODE'
                }
            }
        }

        stage('3. Preview SQL') {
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

        stage('4. Approve prod deploy') {
            when {
                expression { params.ENVIRONMENT == 'prod' }
            }
            steps {
                input message: 'Apply these changes to prod? The SQL is in stage 3 and in pending-changes.sql under Build Artifacts.',
                      ok: 'Deploy to prod'
            }
        }

        stage('5. Update') {
            steps {
                withCredentials([string(credentialsId: "postgres-${params.ENVIRONMENT}-owner-password", variable: 'DB_OWNER_PASSWORD')]) {
                    powershell './schema/liquibase.ps1 $env:TARGET_ENV update; exit $LASTEXITCODE'
                }
            }
        }

        stage('6. Show history') {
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
