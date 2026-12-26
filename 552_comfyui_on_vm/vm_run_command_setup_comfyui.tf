resource "azurerm_virtual_machine_run_command" "run_command_install_nvidia_drivers" {
  name               = "run-command-install-nvidia-drivers"
  location           = azurerm_linux_virtual_machine.vm_linux.location
  virtual_machine_id = azurerm_linux_virtual_machine.vm_linux.id

  # The provider also uses the create timeout as the script timeout (default: 30 minutes).
  timeouts {
    create = "1h"
    update = "1h"
  }

  source {
    script = replace(file("./01-install-nvidia-drivers.sh"), "\r\n", "\n")
  }
}

# The drivers script may schedule a reboot one minute after it completes.
resource "time_sleep" "wait_for_reboot" {
  create_duration = "180s"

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

  depends_on = [time_sleep.wait_for_reboot]
}

variable "hf_token" {
  description = "Hugging Face read token for the gated LTX-2.5 models. Set it with TF_VAR_hf_token; leave empty to skip them."
  type        = string
  sensitive   = true
  default     = ""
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

  # Passed to the script as environment variables. The provider only re-sends protected parameters that
  # changed, so the timestamp re-runs the step (with the token) on every apply made with a token.
  dynamic "protected_parameter" {
    for_each = nonsensitive(var.hf_token != "") ? toset(["HF_TOKEN", "RUN_AT"]) : toset([])

    content {
      name  = protected_parameter.value
      value = protected_parameter.value == "HF_TOKEN" ? var.hf_token : timestamp()
    }
  }

  depends_on = [azurerm_virtual_machine_run_command.run_command_install_comfyui]
}