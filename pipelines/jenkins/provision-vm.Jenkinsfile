// Provisions the Ubuntu VirtualBox VM for one environment with Terraform.
//
// "Build with Parameters" asks for the environment (dev, test or prod), then runs the Terraform
// in infra/<environment>/: init, plan, then apply the saved plan.
//
// Needs a Windows agent with Terraform and VirtualBox installed. infra/tf.ps1 puts VBoxManage on
// PATH and runs Terraform without confirmation prompts.
pipeline {
    agent any

    parameters {
        choice(
            name: 'ENVIRONMENT',
            choices: ['dev', 'test', 'prod'],
            description: 'Environment to provision. Uses the Terraform in infra/<environment>/.'
        )
    }

    options {
        // One build at a time, so two builds never change the same VM or state file together.
        disableConcurrentBuilds()
    }

    environment {
        // Jenkins logs don't render terminal colours.
        TF_CLI_ARGS = '-no-color'
    }

    stages {
        stage('1. Terraform init') {
            steps {
                powershell './infra/tf.ps1 $env:ENVIRONMENT init; exit $LASTEXITCODE'
            }
        }

        stage('2. Terraform validate') {
            steps {
                powershell './infra/tf.ps1 $env:ENVIRONMENT validate; exit $LASTEXITCODE'
            }
        }

        stage('3. Terraform plan') {
            steps {
                powershell './infra/tf.ps1 $env:ENVIRONMENT plan -out=tfplan; exit $LASTEXITCODE'
            }
        }

        stage('4. Terraform apply') {
            steps {
                // Applies exactly the plan from step 3.
                powershell './infra/tf.ps1 $env:ENVIRONMENT apply tfplan; exit $LASTEXITCODE'
            }
        }

        stage('5. Show VM') {
            steps {
                powershell './infra/tf.ps1 $env:ENVIRONMENT output; exit $LASTEXITCODE'
            }
        }
    }

    post {
        always {
            echo "Environment: ${params.ENVIRONMENT}"
        }
    }
}
