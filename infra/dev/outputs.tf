output "vm_name" {
  description = "Name of the VM in VirtualBox"
  value       = virtualbox_vm.ubuntu.name
}

output "ip_address" {
  description = "Host-only address of the VM, reachable from the host"
  value       = virtualbox_vm.ubuntu.network_adapter[1].ipv4_address
}
