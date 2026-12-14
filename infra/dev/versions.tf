terraform {
  required_version = ">= 1.5"

  required_providers {
    # Community VirtualBox provider. It drives VBoxManage, so VirtualBox must be
    # installed on the machine running Terraform and VBoxManage must be on PATH.
    virtualbox = {
      source  = "terra-farm/virtualbox"
      version = "0.2.2-alpha.1"
    }
  }
}

provider "virtualbox" {}
