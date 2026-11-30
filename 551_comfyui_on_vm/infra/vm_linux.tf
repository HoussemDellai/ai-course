resource "azurerm_public_ip" "pip_vm_linux" {
  name                = "pip-vm-linux"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  allocation_method   = "Static"
  sku                 = "Standard"

  lifecycle {
    ignore_changes = [ip_tags]
  }
}

resource "azurerm_network_interface" "nic_vm_linux" {
  name                = "nic-vm-linux"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.snet_vm.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pip_vm_linux.id
  }
}

variable "admin_password" {
  description = "Linux VM administrator password. Supply it through TF_VAR_admin_password."
  type        = string
  sensitive   = true
}

resource "azurerm_linux_virtual_machine" "vm_linux" {
  name                            = "vm-linux-comfyui"
  resource_group_name             = azurerm_resource_group.rg.name
  location                        = azurerm_resource_group.rg.location
  size                            = "Standard_NC24ads_A100_v4"
  disable_password_authentication = false
  admin_username                  = "azureuser"
  admin_password                  = var.admin_password
  priority                        = "Spot"
  eviction_policy                 = "Deallocate"
  network_interface_ids           = [azurerm_network_interface.nic_vm_linux.id]
  disk_controller_type            = "SCSI" # "NVMe" is not supported in this SKU

  os_disk {
    name                 = "os-disk-vm-linux"
    caching              = "ReadOnly"        # "ReadWrite" # None, ReadOnly and ReadWrite.
    storage_account_type = "StandardSSD_LRS" # "Standard_LRS"
    disk_size_gb         = 1024              # GB
  }

  source_image_reference {
    publisher = "canonical"
    offer     = "ubuntu-26_04-lts"
    sku       = "pro-minimal"
    version   = "latest"
  }

  boot_diagnostics {
    storage_account_uri = null
  }

  lifecycle {
    ignore_changes = [bypass_platform_safety_checks_on_user_schedule_enabled]
  }
}

output "vm_linux_private_ip" {
  value = azurerm_network_interface.nic_vm_linux.private_ip_address
}

output "vm_linux_public_ip" {
  value = azurerm_public_ip.pip_vm_linux.ip_address
}

output "comfyui_ssh_tunnel" {
  value = "ssh -N -L 8188:localhost:8188 azureuser@${azurerm_public_ip.pip_vm_linux.ip_address}"
}
