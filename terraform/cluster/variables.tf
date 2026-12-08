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

variable "node_type" {
  type = string
  default = "t3.medium"
}
variable "vpc_id" { type = string }
variable "vpc_cidr" { type = string }
variable "public_subnet_id" { type = string }
variable "public_route_table_id" { type = string }
variable "bastion_sg_id" { type = string }
variable "key_bucket" { type = string }
variable "node_profile" { type = string }
variable "azs" { type = list(string) }
