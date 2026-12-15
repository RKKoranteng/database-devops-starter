// Provisions one environment's database server: the Ubuntu VirtualBox VM with Terraform, then
// Postgres on it with Ansible.
//
// "Build with Parameters" asks for the environment (dev, test or prod), then:
//   1-5. runs the Terraform in infra/servers/<environment>/: init, validate, plan, apply the saved plan
//   6.   runs the Ansible playbook in infra/database/ on the new VM, with the environment's
//        inventory in infra/database/inventories/<environment>/
//
// Needs a Windows agent with Terraform and VirtualBox installed. infra/servers/tf.ps1 puts
// VBoxManage on PATH and runs Terraform without confirmation prompts.
//
// Jenkins credentials (Manage Jenkins > Credentials):
//   vm-ssh-key                        SSH Username with private key: the user and key that log in to the VMs
//   postgres-<env>-owner-password     Secret text, one per environment: password for the database owner role
pipeline {
    agent any

    parameters {
        choice(
            name: 'ENVIRONMENT',
            choices: ['dev', 'test', 'prod'],
            description: 'Environment to provision. Uses the Terraform in infra/servers/<environment>/.'
        )
    }

    options {
        // One build at a time, so two builds never change the same VM or state file together.
        disableConcurrentBuilds()
    }

    environment {
        // Jenkins logs don't render terminal colours.
        TF_CLI_ARGS = '-no-color'
        // The chosen environment, for the PowerShell steps. Taken from params rather than read as
        // $env:ENVIRONMENT, which Jenkins only sets when the build is started with parameters.
        TARGET_ENV = "${params.ENVIRONMENT}"
    }

    stages {
        stage('1. Terraform init') {
            steps {
                powershell './infra/servers/tf.ps1 $env:TARGET_ENV init; exit $LASTEXITCODE'
            }
        }

        stage('2. Terraform validate') {
            steps {
                powershell './infra/servers/tf.ps1 $env:TARGET_ENV validate; exit $LASTEXITCODE'
            }
        }

        stage('3. Terraform plan') {
            steps {
                powershell './infra/servers/tf.ps1 $env:TARGET_ENV plan -out=tfplan; exit $LASTEXITCODE'
            }
        }

        stage('4. Terraform apply') {
            steps {
                // Applies exactly the plan from step 3.
                powershell './infra/servers/tf.ps1 $env:TARGET_ENV apply tfplan; exit $LASTEXITCODE'
            }
        }

        stage('5. Show VM') {
            steps {
                powershell './infra/servers/tf.ps1 $env:TARGET_ENV output; exit $LASTEXITCODE'
                script {
                    // The VM's name and address, for the database stages.
                    env.VM_NAME = powershell(returnStdout: true, script: './infra/servers/tf.ps1 $env:TARGET_ENV output -raw vm_name').trim()
                    env.VM_IP = powershell(returnStdout: true, script: './infra/servers/tf.ps1 $env:TARGET_ENV output -raw ip_address').trim()
                    if (!env.VM_IP) {
                        error "Terraform didn't report an IP address for ${env.VM_NAME}"
                    }
                }
            }
        }

        stage('6. Provision Postgres') {
            steps {
                // Copies infra/database/ to the VM and runs the Ansible playbook there with this environment's
                // inventory (infra/database/inventories/<environment>/).
                withCredentials([
                    sshUserPrivateKey(credentialsId: 'vm-ssh-key', keyFileVariable: 'SSH_KEY', usernameVariable: 'SSH_USER'),
                    string(credentialsId: "postgres-${params.ENVIRONMENT}-owner-password", variable: 'DB_OWNER_PASSWORD')
                ]) {
                    powershell '''
                        ./infra/database/provision.ps1 -Environment $env:TARGET_ENV -VmName $env:VM_NAME -VmIp $env:VM_IP `
                            -SshUser $env:SSH_USER -SshKey $env:SSH_KEY
                        exit $LASTEXITCODE
                    '''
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
