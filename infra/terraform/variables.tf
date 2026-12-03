variable "subscription_id" {
  description = "Azure subscription ID (az account show --query id -o tsv). Null = take from ARM_SUBSCRIPTION_ID."
  type        = string
  default     = null
}

variable "project_name" {
  description = "Short name used as a prefix for all resources (lowercase letters and digits)."
  type        = string
  default     = "devopsapp"

  validation {
    condition     = can(regex("^[a-z0-9]{3,12}$", var.project_name))
    error_message = "project_name must be 3-12 lowercase letters/digits (used in the storage account name)."
  }
}

variable "location" {
  description = "Azure region. Azure for Students may only allow some regions."
  type        = string
  default     = "swedencentral"
}

variable "vm_size" {
  description = "VM size."
  type        = string
  default     = "Standard_B2ts_v2"
}

variable "admin_username" {
  description = "Admin user on the VM."
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key used to log in to the VM."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "admin_ip_cidr" {
  description = "CIDR allowed to reach SSH (22), e.g. \"203.0.113.10/32\". GitHub Actions runners need SSH too, see README."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_ip_cidr, 0))
    error_message = "admin_ip_cidr must be a valid CIDR, e.g. 203.0.113.10/32."
  }
}

variable "os_disk_size_gb" {
  description = "OS disk size in GB."
  type        = number
  default     = 30
}

variable "backup_retention_days" {
  description = "Delete backup blobs older than this many days."
  type        = number
  default     = 7
}

variable "tags" {
  description = "Tags added to every resource."
  type        = map(string)
  default = {
    project = "devops-course"
    managed = "terraform"
  }
}
