variable "vm_name" {
  description = "Name of the VM in VirtualBox"
  type        = string
  default     = "dev-psql"
}

variable "image" {
  description = "Ubuntu Vagrant box (.box) for VirtualBox: a URL or a local path"
  type        = string
  default     = "https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64-vagrant.box"
}

variable "cpus" {
  description = "Number of virtual CPUs"
  type        = number
  default     = 2
}

variable "memory" {
  description = "Memory, for example \"2048 mib\" or \"4 gib\""
  type        = string
  default     = "2048 mib"
}

variable "host_only_adapter" {
  description = "VirtualBox host-only network adapter the VM joins, so the host can reach it (VirtualBox > File > Tools > Network Manager)"
  type        = string
  default     = "VirtualBox Host-Only Ethernet Adapter"
}
