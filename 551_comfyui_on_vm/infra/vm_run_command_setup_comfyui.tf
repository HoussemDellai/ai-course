resource "azurerm_virtual_machine_run_command" "run_command_install_nvidia_drivers" {
  name               = "run-command-install-nvidia-drivers"
  location           = azurerm_linux_virtual_machine.vm_linux.location
  virtual_machine_id = azurerm_linux_virtual_machine.vm_linux.id

  source {
    script = replace(file("./01-install-nvidia-drivers.sh"), "\r\n", "\n")
  }
}

# Allow the driver installation to settle before installing ComfyUI.
resource "time_sleep" "wait_20_seconds" {
  create_duration = "20s"

  # Re-run the wait whenever the drivers script changes.
  triggers = {
    script_hash = filesha256("./01-install-nvidia-drivers.sh")
  }

  depends_on = [azurerm_virtual_machine_run_command.run_command_install_nvidia_drivers]
}

resource "azurerm_virtual_machine_run_command" "run_command_install_comfyui" {
  name               = "run-command-install-comfyui"
  location           = azurerm_linux_virtual_machine.vm_linux.location
  virtual_machine_id = azurerm_linux_virtual_machine.vm_linux.id

  timeouts {
    create = "2h"
    update = "2h"
  }

  source {
    script = replace(file("./02-install-comfyui.sh"), "\r\n", "\n")
  }

  depends_on = [time_sleep.wait_20_seconds]
}

resource "azurerm_virtual_machine_run_command" "run_command_download_models" {
  name               = "run-command-download-models"
  location           = azurerm_linux_virtual_machine.vm_linux.location
  virtual_machine_id = azurerm_linux_virtual_machine.vm_linux.id

  timeouts {
    create = "4h"
    update = "4h"
  }

  source {
    script = replace(file("./03-download-models.sh"), "\r\n", "\n")
  }

  depends_on = [azurerm_virtual_machine_run_command.run_command_install_comfyui]
}