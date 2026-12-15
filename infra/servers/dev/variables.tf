variable "vm_name" {
  description = "Name of the VM in VirtualBox"
  type        = string
  default     = "dev-psql"
}

variable "image" {
  # Must include VirtualBox Guest Additions: the provider reads the VM's IP address from them and
  # fails with "can't convert vbox network to terraform data" without them. Bento boxes include
  # them; Ubuntu's own cloud-image boxes don't.
  description = "Ubuntu Vagrant box (.box) for VirtualBox, with Guest Additions: a URL or a local path"
  type        = string
  default     = "https://vagrantcloud.com/bento/boxes/ubuntu-22.04/versions/202510.26.0/providers/virtualbox/amd64/vagrant.box"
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

variable "bridge_adapter" {
  # List the choices with: VBoxManage list bridgedifs (pick one whose Status is Up).
  description = "Host network adapter the VM bridges onto. It must be connected: the VM gets its address from that network."
  type        = string
  default     = "Intel(R) Wi-Fi 7 BE200 320MHz"
}
