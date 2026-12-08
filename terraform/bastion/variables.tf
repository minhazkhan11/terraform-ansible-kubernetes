variable "region" {
  type = string
  default = "ap-south-1"
}

variable "project" {
  type = string
  default = "k8s-ha-lab"
  validation {
    condition = can(regex("^[a-z][a-z0-9-]{2,19}$", var.project))
    error_message = "Use 3-20 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "admin_cidr" {
  type = string
  validation {
    condition = can(cidrnetmask(var.admin_cidr)) && endswith(var.admin_cidr, "/32")
    error_message = "Supply your public IPv4 address as /32."
  }
}

variable "public_key_path" { type = string }

variable "bastion_type" {
  type = string
  default = "t3.small"
}
