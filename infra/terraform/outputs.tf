output "public_ip" {
  description = "Static public IP of the VM."
  value       = azurerm_public_ip.main.ip_address
}

output "ssh_command" {
  description = "Command to SSH into the VM."
  value       = "ssh ${var.admin_username}@${azurerm_public_ip.main.ip_address}"
}

output "storage_account_name" {
  description = "Storage account for pg_dump backups."
  value       = azurerm_storage_account.backups.name
}

output "storage_container_name" {
  description = "Blob container for pg_dump backups."
  value       = azurerm_storage_container.pg_backups.name
}

output "storage_account_key" {
  description = "Primary access key of the backup storage account."
  value       = azurerm_storage_account.backups.primary_access_key
  sensitive   = true
}
