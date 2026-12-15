output "vm_name" {
  description = "Name of the VM in VirtualBox"
  value       = virtualbox_vm.ubuntu.name
}

output "ip_address" {
  description = "Address of the VM on the host's network"
  value       = virtualbox_vm.ubuntu.network_adapter[0].ipv4_address
}
