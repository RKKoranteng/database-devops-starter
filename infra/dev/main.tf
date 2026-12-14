# Ubuntu VM in VirtualBox for local development.
#
# Two network adapters:
#   1. NAT: outbound internet access (apt, docker pulls).
#   2. Host-only: a private address the host can reach (ssh, psql).
resource "virtualbox_vm" "ubuntu" {
  name   = var.vm_name
  image  = var.image
  cpus   = var.cpus
  memory = var.memory

  network_adapter {
    type = "nat"
  }

  network_adapter {
    type           = "hostonly"
    host_interface = var.host_only_adapter
  }
}
