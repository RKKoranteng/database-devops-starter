# Ubuntu VM in VirtualBox for local development.
#
# One bridged network adapter: the VM joins the host's network and gets its own address there, so it
# has internet access (apt, docker pulls) and the host can reach it (ssh, psql).
#
# Use a single adapter. The provider waits for every adapter to report an IP address, but the Bento
# image only brings up the first network interface, so a second adapter never gets one and the
# apply times out.
resource "virtualbox_vm" "ubuntu" {
  name   = var.vm_name
  image  = var.image
  cpus   = var.cpus
  memory = var.memory

  network_adapter {
    type           = "bridged"
    host_interface = var.bridge_adapter
  }
}
