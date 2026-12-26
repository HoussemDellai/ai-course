# Running Text to Image and Text to Video with ComfyUI and Nvidia A100 GPU

This guide provides instructions on how to set up and run `Text to Image` and `Text to Video` generation using `ComfyUI` with an `Nvidia A100 GPU` on Azure.

## Steps to create the infrastructure

### Option 1. Using Terraform (Recommended)

In this guide, the provided Terraform template will create the following:

0. Create the infrastructure for an Ubuntu VM with `Nvidia A100 GPU`
1. Install CUDA drivers on the VM
2. Install `ComfyUI` on the VM
3. Download the models for Text to Image (`Z-Image-Turbo`, `Qwen Image 2512` and `MiniMax H3 Image`), Text to Video (`Wan 2.2` and `MiniMax H3`) and Image to Video (`Wan 2.2`, and `LTX-2.5` with a Hugging Face token)

The VM is a [Spot VM](https://learn.microsoft.com/en-us/azure/virtual-machines/spot-vms), so it needs at least 24 vCPUs of regional low-priority quota in `swedencentral`, not on-demand A100 quota. Azure can evict (deallocate) it at any time; start it again with `az vm start -g rg-vm-linux-gpu-comfyui -n vm-linux-comfyui`.

Supply the required sensitive `admin_password` variable through `TF_VAR_admin_password` or Terraform's interactive prompt. No password is included in source. Terraform's `sensitive` flag redacts CLI output; it does not protect the value in state or saved plan files. Do not commit or share files containing credentials.

```sh
# Initialize Terraform
terraform init

# Review the Terraform plan
terraform plan -out=tfplan

# Apply the Terraform configuration to create resources
terraform apply tfplan
```

Installation and model downloads can take substantially longer than 15 minutes. Terraform allows up to one hour for the driver installation, two hours for ComfyUI installation and four hours for model downloads.

If a step fails (for example, after a Spot eviction), start the VM, delete the failed Run Command (Terraform may not record it in its state), then apply again. Partially downloaded models are resumed.

The Run Command agent keeps a `.mrseq` sequence file per command name, and deleting the command doesn't remove it. A recreated command with the same name can then be skipped as "already processed" and stay `Pending`, so remove the file before applying:

```sh
az vm run-command delete -g rg-vm-linux-gpu-comfyui --vm-name vm-linux-comfyui --name <run-command-name> --yes
az vm run-command invoke -g rg-vm-linux-gpu-comfyui -n vm-linux-comfyui --command-id RunShellScript --scripts "rm -f /var/lib/waagent/Microsoft.CPlat.Core.RunCommandHandlerLinux-*/<run-command-name>.mrseq"
terraform apply
```

The driver Run Command does not reboot the VM while it is running, because that interrupts completion reporting. If the NVIDIA driver was installed for a newer kernel than the running one, the script schedules a reboot one minute after it completes, and Terraform waits three minutes before installing ComfyUI.

#### LTX-2.5 (gated models)

LTX-2.5 Image to Video needs about 37 GiB of models from the gated [Lightricks/LTX-2.5](https://huggingface.co/Lightricks/LTX-2.5) repository. Without a token, the download step skips them. To get them:

1. Sign in to Hugging Face and accept the license on the model page.
2. Create a token with the `Read` role at https://huggingface.co/settings/tokens.
3. In PowerShell, run:

```powershell
$env:TF_VAR_hf_token = [System.Net.NetworkCredential]::new('', (Read-Host 'Hugging Face token' -AsSecureString)).Password
terraform apply "-target=azurerm_virtual_machine_run_command.run_command_download_models"
```

Each apply with the token set re-runs the download step and skips files already there, so if it fails (for example, because the license isn't accepted yet), fix that and run the same command again. Terraform stores the token in plaintext in `terraform.tfstate` and `terraform.tfstate.backup`, so don't share those files.

The following resources will be created:

![Azure created resources](./images/resources.png)

After deployment, open ComfyUI in your browser at `http://<VM_PUBLIC_IP>:8188`. Get the public IP with:

```sh
terraform output -raw vm_linux_public_ip
```

ComfyUI listens on all interfaces and the NSG allows inbound TCP `8188` from any source. **ComfyUI has no authentication:** anyone who finds the IP can run workflows on your GPU and see your outputs, and it runs as `root`. ComfyUI-Manager also lets them install custom nodes from the Comfy Registry, which run code on the VM; to block that, set `security_level = strong` in `/root/comfy/ComfyUI/user/__manager/config.ini` and restart `comfyui.service`. To limit access, restrict `source_address_prefix` of the `allow_http` rule to your own IP. Deallocate the VM when you are not using it: `az vm deallocate -g rg-vm-linux-gpu-comfyui -n vm-linux-comfyui`.

You can also use an SSH tunnel. Keep it running in a terminal:

```sh
terraform output -raw comfyui_ssh_tunnel
```

Copy and run the printed SSH command, then open `http://localhost:8188` in your browser.
SSH will prompt for the administrator password; no SSH key is configured by this Terraform template. The NSG currently allows SSH from any source, so restrict port 22 to trusted IP addresses before deploying password authentication. Some subscription governance policies remove inbound SSH rules automatically; in that case, manage the VM with `az vm run-command invoke`.

The Terraform installer installs ComfyUI in `/root/comfy/ComfyUI` and configures `comfyui.service` to start it automatically after a VM reboot and restart it if it fails.

If ComfyUI doesn't respond (or the SSH tunnel reports `channel ... open failed: connect failed: Connection refused`), check the service on the VM:

```sh
sudo systemctl status --no-pager comfyui.service
sudo journalctl -u comfyui.service -n 50 --no-pager
sudo systemctl restart comfyui.service
curl --fail http://127.0.0.1:8188/ -o /dev/null
```

Allow ComfyUI a few minutes to initialize before running the final check. Older deployments that only used `comfy launch --background` have no systemd service and do not automatically restart after a VM reboot.

### Option 2. Manual Setup

### 0. Create a Virtual Machine with Nvidia A100 GPU

Create an Azure virtual machine with an `Nvidia A100` GPU, such as `Standard_NC24ads_A100_v4`, and `Ubuntu Pro 26.04 LTS`. Disable Secure Boot if installing GPU drivers with the Custom Extension.

### 1. Install Nvidia GPU and CUDA Drivers

SSH into the Ubuntu VM and install the CUDA drivers by following the official Microsoft documentation: [Install CUDA drivers on N-series VMs](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/n-series-driver-setup#install-cuda-drivers-on-n-series-vms).

```sh
# 1. Install ubuntu-drivers utility:
sudo apt-get update
sudo apt-get install ubuntu-drivers-common -y

# 2. Install the latest NVIDIA drivers:
sudo ubuntu-drivers install

# 3. Download and install the CUDA toolkit from NVIDIA:
wget https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2604/x86_64/cuda-keyring_1.1-1_all.deb
sudo dpkg -i cuda-keyring_1.1-1_all.deb
sudo apt-get update
sudo apt-get -y install cuda-toolkit-13-3

# 4. Reboot the system to apply changes
sudo reboot
```

The machine will now reboot. After rebooting, you can verify the installation of the NVIDIA drivers and CUDA toolkit.

```sh
# 5. Verify that the GPU is correctly recognized (after reboot):
nvidia-smi

# 6. We recommend that you periodically update NVIDIA drivers after deployment.
sudo apt-get update
sudo apt-get full-upgrade -y
```

### 2. Install ComfyUI on Ubuntu

Follow the instructions from the ComfyUI Wiki to install ComfyUI on your Ubuntu VM using Comfy CLI: [Install ComfyUI using Comfy CLI](https://comfyui-wiki.com/en/install/install-comfyui/install-comfyui-on-linux).

```sh
# Step 1: System Environment Preparation
# ComfyUI requires Python 3.12 or higher (Python 3.13 is recommended). Check your Python version:
python3 --version

# If Python is not installed or the version is too low, install it following these steps:
sudo apt-get update
# python3-dev and gcc let PyTorch's Triton kernels compile at runtime; without them image generation fails.
sudo apt-get install python3 python3-pip python3-venv python3-dev gcc -y

# Create Virtual Environment
# Using a virtual environment can avoid package conflict issues
python3 -m venv comfy-env
 
# Activate the virtual environment
source comfy-env/bin/activate
# Note: You need to activate the virtual environment each time before using ComfyUI. To exit the virtual environment, use the deactivate command.

# Step 2: Install Comfy CLI
# Install comfy-cli in the activated virtual environment:
pip install comfy-cli

# Step 3: Install ComfyUI using Comfy CLI with NVIDIA GPU Support and PyTorch for CUDA 13.0 (cu130)
# Without --cuda-version, comfy installs a cu126 build of PyTorch (ComfyUI needs cu130+ for optimized CUDA ops)
# use 'yes' to accept all prompts
yes | comfy install --nvidia --cuda-version 13.0

# Step 4: Verify PyTorch can use the GPU
python -c "import torch; print('torch', torch.__version__, 'cuda', torch.version.cuda, 'available', torch.cuda.is_available())"

# Step 5. Launch ComfyUI
# By default, ComfyUI will run on http://localhost:8188.
# and don't forget the double -- 
comfy launch --background -- --listen 127.0.0.1 --port 8188
```

For remote browser access, create an SSH tunnel in a separate terminal:

```sh
ssh -N -L 8188:localhost:8188 azureuser@<VM_PUBLIC_IP>
```

Enter the administrator password when prompted, then open `http://localhost:8188`. ComfyUI launched with `--listen 127.0.0.1` can't be reached on the public IP; launch it with `--listen 0.0.0.0` to use the Terraform NSG's `8188` rule (there is no authentication).

>Note that you can run ComfyUI with different modes based on your hardware capabilities:
`--cpu`: Use CPU mode, if you don't have a compatible GPU
`--lowvram`: Low VRAM mode
`--novram`: Ultra-low VRAM mode

## 3. Using ComfyUI for Text to Image

Once ComfyUI is running and the SSH tunnel is open, access the web interface at `http://localhost:8188`.

You can create Text to Image generation workflows using the templates available in ComfyUI.

Go to Workflows and select a Text to Image template to get started. Choose `Z-Image-Turbo Text to Image` as an example.

![ComfyUI Text to Image](./images/choose-template-t2i.png)

After that, ComfyUI will detect that there are some missing models to download.

![ComfyUI Download Models](./images/missing-models.png)

You will need to download each model into its corresponding folder. For example, the Stable Diffusion model should be placed in the `models/Stable-diffusion` folder.
The models download links and their corresponding folders are shown in the ComfyUI interface.

Let's download the required models for `Z-Image-Turbo`.

```sh
cd comfy/ComfyUI/

wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/text_encoders/qwen_3_4b.safetensors

wget -P models/vae/ https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/vae/ae.safetensors

wget -P models/diffusion_models/ https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/diffusion_models/z_image_turbo_bf16.safetensors

wget -P models/loras/ https://huggingface.co/tarn59/pixel_art_style_lora_z_image_turbo/resolve/main/pixel_art_style_z_image_turbo.safetensors
```

![comfy-model-download-cli.png](./images/comfy-model-download-cli.png)

>Note that here you can either use `comfy model download` command or `wget` to download the models into their corresponding folders.

Once the models are downloaded, you can run the Text to Video workflow in ComfyUI. You can also change the parameters as needed like the prompt.

![ComfyUI Text to Image](./images/comfyui-portal.png)

When ready, click the Run blue button at the top right to start generating the image. It will take some time depending on the size of the image and the complexity of the prompt. Then you should see the generated image in the output node.

## 5. Using ComfyUI for Text to Video

To use ComfyUI for Text to Video generation, you can select a Text to Video template from the Workflows section. Choose `Wan 2.2 Text to Video` as an example.

Then you will need to install the required models for `Wan 2.2 Text to Video`.

```sh
wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors

wget -P models/vae/ https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/vae/wan_2.1_vae.safetensors

wget -P models/diffusion_models/ https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/diffusion_models/wan2.2_t2v_low_noise_14B_fp8_scaled.safetensors  

wget -P models/diffusion_models/ https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/diffusion_models/wan2.2_t2v_high_noise_14B_fp8_scaled.safetensors

wget -P models/loras/ https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras/wan2.2_t2v_lightx2v_4steps_lora_v1.1_high_noise.safetensors

wget -P models/loras/ https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras/wan2.2_t2v_lightx2v_4steps_lora_v1.1_low_noise.safetensors
```

Models for `Wan 2.2 Image to Video` can be downloaded similarly. It also uses the `umt5_xxl` text encoder and `wan_2.1_vae` VAE downloaded above.

```sh
wget -P models/diffusion_models/ https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/diffusion_models/wan2.2_i2v_low_noise_14B_fp8_scaled.safetensors

wget -P models/diffusion_models/ https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/diffusion_models/wan2.2_i2v_high_noise_14B_fp8_scaled.safetensors

wget -P models/loras/ https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras/wan2.2_i2v_lightx2v_4steps_lora_v1_low_noise.safetensors

wget -P models/loras/ https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras/wan2.2_i2v_lightx2v_4steps_lora_v1_high_noise.safetensors
```

Models for `LTX-2` Text to Video can be downloaded similarly.

```sh
wget -P models/checkpoints/ https://huggingface.co/Lightricks/LTX-2/resolve/main/ltx-2-19b-dev-fp8.safetensors

wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/ltx-2/resolve/main/split_files/text_encoders/gemma_3_12B_it_fp4_mixed.safetensors

wget -P models/latent_upscale_models/ https://huggingface.co/Lightricks/LTX-2/resolve/main/ltx-2-spatial-upscaler-x2-1.0.safetensors

wget -P models/loras/ https://huggingface.co/Lightricks/LTX-2/resolve/main/ltx-2-19b-distilled-lora-384.safetensors

wget -P models/loras/ https://huggingface.co/Lightricks/LTX-2-19b-LoRA-Camera-Control-Dolly-Left/resolve/main/ltx-2-19b-lora-camera-control-dolly-left.safetensors
```

Models for `LTX-2.5` Image to Video: the Lightricks ones are gated, so first accept the license at https://huggingface.co/Lightricks/LTX-2.5.

```sh
wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/gemma-4/resolve/main/text_encoders/gemma4_e2b_it_int8_convrot.safetensors

pip install -U huggingface_hub
hf auth login
hf download Lightricks/LTX-2.5 --local-dir models \
  text_encoders/gemma4-12b-with-proj-ltx-2.5-comfy-int8-convrot.safetensors \
  diffusion_models/ltx-2.5-22b-distilled-transformer-comfy-int8-convrot.safetensors \
  vae/ltx-2.5-video-vae-bf16.safetensors \
  vae/ltx-2.5-audio-vae-bf16.safetensors \
  latent_upscale_models/ltx-2.5-latent-spatial-upscaler-x2-bf16-1.0.safetensors
```

Models for `Qwen Image 2512` Text to Image can be downloaded similarly.

```sh
wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/text_encoders/qwen_2.5_vl_7b_fp8_scaled.safetensors

wget -P models/vae/ https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/vae/qwen_image_vae.safetensors

wget -P models/diffusion_models/ https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/diffusion_models/qwen_image_2512_fp8_e4m3fn.safetensors

wget -P models/loras/ https://huggingface.co/lightx2v/Qwen-Image-Lightning/resolve/main/Qwen-Image-Lightning-4steps-V1.0.safetensors

wget -P models/loras/ https://huggingface.co/lightx2v/Qwen-Image-2512-Lightning/resolve/main/Qwen-Image-2512-Lightning-4steps-V1.0-fp32.safetensors
```

Models for Flux2 Klein Text to Image 9B can be downloaded similarly.

```sh
wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/flux2-klein-9B/resolve/main/split_files/text_encoders/qwen_3_8b_fp8mixed.safetensors

wget -P models/vae/ https://huggingface.co/Comfy-Org/flux2-dev/resolve/main/split_files/vae/flux2-vae.safetensors

wget -P models/diffusion_models/ https://huggingface.co/black-forest-labs/FLUX.2-klein-base-9b-fp8/resolve/main/flux-2-klein-base-9b-fp8.safetensors

wget -P models/diffusion_models/ https://huggingface.co/black-forest-labs/FLUX.2-klein-9b-fp8/resolve/main/flux-2-klein-9b-fp8.safetensors
```

Models for `MiniMax H3 Image` Text to Image (about 53 GiB) can be downloaded similarly. `qwen3.5_9b_w4a8_gptq` is used by the template's optional prompt expander.

```sh
wget -P models/diffusion_models/ https://huggingface.co/Comfy-Org/MiniMax-H3-Image/resolve/main/diffusion_models/minimax_h3_image_pruned_int8_convrot.safetensors

wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/MiniMax-H3-Image/resolve/main/text_encoders/qwen3vl_32b_minimax_h3_int8_convrot.safetensors

wget -P models/vae/ https://huggingface.co/Comfy-Org/MiniMax-H3-Image/resolve/main/vae/minimax_h3_image_vae_fp16.safetensors

wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/MiniMax-H3-Image/resolve/main/text_encoders/qwen3.5_9b_w4a8_gptq.safetensors
```

## Monitoring GPU Usage

You can monitor the GPU usage on your VM using the `nvidia-smi` command. This will show you the current GPU utilization, memory usage, and the processes that are using the GPU.

```sh
nvidia-smi
# +-----------------------------------------------------------------------------------------+
# | NVIDIA-SMI 580.126.09             Driver Version: 580.126.09     CUDA Version: 13.0     |
# +-----------------------------------------+------------------------+----------------------+
# | GPU  Name                 Persistence-M | Bus-Id          Disp.A | Volatile Uncorr. ECC |
# | Fan  Temp   Perf          Pwr:Usage/Cap |           Memory-Usage | GPU-Util  Compute M. |
# |                                         |                        |               MIG M. |
# |=========================================+========================+======================|
# |   0  NVIDIA A100                     Off |   00000001:00:00.0 Off |                    0 |
# | N/A   50C    P0             97W /  400W |   34719MiB / 81920MiB |      0%      Default |
# |                                         |                        |             Disabled |
# +-----------------------------------------+------------------------+----------------------+

# +-----------------------------------------------------------------------------------------+
# | Processes:                                                                              |
# |  GPU   GI   CI              PID   Type   Process name                        GPU Memory |
# |        ID   ID                                                               Usage      |
# |=========================================================================================|
# |    0   N/A  N/A            5004      C   ...mfyui/0/comfy-env/bin/python3      34710MiB |
# +-----------------------------------------------------------------------------------------+
```

You can watch for the GPU utilization and memory usage to see how ComfyUI is utilizing the GPU resources during Text to Image and Text to Video generation.

```sh
watch -n 1 nvidia-smi
```

There is also an option to use `gpustat` for a more concise view of GPU usage. You can install it with the following command:

```sh
sudo apt-get update
sudo apt-get install gpustat
```

Then you can run `gpustat` to monitor GPU usage:

```sh
gpustat
# vm-linux-comfyui    Sat Mar 21 15:18:09 2026  580.126.09
# [0] NVIDIA A100 | 42°C,   0 % | 34718 / 81920 MB | root(34710M)
```

You can also use `gpustat` with the `--watch` option to continuously monitor the GPU usage in real-time:

```sh
gpustat --show-power --watch | grep "NVIDIA A100"
```

## Important notes

Secure Boot is not supported using Windows or Linux extensions. For more information on manually installing GPU drivers with Secure Boot enabled, see Azure N-series GPU driver setup for Linux. Src: https://learn.microsoft.com/en-us/azure/virtual-machines/extensions/hpccompute-gpu-linux

## Sources

- [Install CUDA drivers on N-series VMs](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/n-series-driver-setup#install-cuda-drivers-on-n-series-vms)

- [Install ComfyUI using Comfy CLI](https://comfyui-wiki.com/en/install/install-comfyui/install-comfyui-on-linux)