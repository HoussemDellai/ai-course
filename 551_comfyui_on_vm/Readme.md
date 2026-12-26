# Running Text to Image and Text to Video with ComfyUI and Nvidia A100 GPU

This guide provides instructions on how to set up and run `Text to Image` and `Text to Video` generation using `ComfyUI` with an `Nvidia A100 GPU` on Azure.

## Steps to create the infrastructure

### Option 1. Using Terraform (Recommended)

In this guide, the provided Terraform template will create the following:

0. Create the infrastructure for an Ubuntu VM with `Nvidia A100 GPU`
1. Install CUDA drivers on the VM
2. Install `ComfyUI` on the VM
3. Download the models for Text to Image (`Z-Image-Turbo`) and Text to Video generation (`Wan 2.2` and `LTX-2`)

Supply the required sensitive `admin_password` variable through `TF_VAR_admin_password` or Terraform's interactive prompt. No password is included in source. Terraform's `sensitive` flag redacts CLI output; it does not protect the value in state or saved plan files. Do not commit or share files containing credentials.

```sh
# Initialize Terraform
terraform init

# Review the Terraform plan
terraform plan -out=tfplan

# Apply the Terraform configuration to create resources
terraform apply tfplan
```

Installation and model downloads can take substantially longer than 15 minutes. Terraform allows up to two hours for ComfyUI installation and four hours for model downloads.

The driver Run Command does not reboot the VM, because rebooting inside it interrupts completion reporting. It loads and verifies the NVIDIA driver instead. If it reports that a reboot is required, restart the VM separately before retrying Terraform.

The following resources will be created:

![Azure created resources](./images/resources.png)

After deployment, keep the SSH tunnel running in a terminal:

```sh
terraform output -raw comfyui_ssh_tunnel
```

Copy and run the printed SSH command, then open `http://localhost:8188` in your browser. ComfyUI listens only on the VM's loopback interface.
SSH will prompt for the administrator password; no SSH key is configured by this Terraform template. The NSG currently allows SSH from any source, so restrict port 22 to trusted IP addresses before deploying password authentication.

The Terraform installer configures `comfyui.service` to start ComfyUI automatically after a VM reboot and restart it if it fails.

If the SSH tunnel reports `channel ... open failed: connect failed: Connection refused`, SSH is connected but nothing is accepting connections on the VM's loopback port `8188`. In a second terminal, SSH into the VM and check the service:

```sh
ssh azureuser@<VM_PUBLIC_IP>
sudo systemctl status --no-pager comfyui.service
sudo journalctl -u comfyui.service -n 50 --no-pager
sudo systemctl start comfyui.service
curl --fail http://127.0.0.1:8188/ -o /dev/null
```

Allow ComfyUI a few minutes to initialize before running the final check. Older deployments that only used `comfy launch --background` have no systemd service and do not automatically restart after a VM reboot.

The current Terraform NSG still allows inbound TCP port `8188` from any source. The loopback binding prevents direct access to ComfyUI, but restrict or remove this broad rule if the service is ever configured to listen on an external interface.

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
sudo apt-get install python3 python3-pip python3-venv -y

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

Enter the administrator password when prompted, then open `http://localhost:8188`. The Terraform NSG currently allows inbound TCP `8188` from any source, but ComfyUI is bound to loopback and cannot be reached through that rule.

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

Models for `LTX-2` Text to Video can be downloaded similarly.

```sh
wget -P models/checkpoints/ https://huggingface.co/Lightricks/LTX-2/resolve/main/ltx-2-19b-dev-fp8.safetensors

wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/ltx-2/resolve/main/split_files/text_encoders/gemma_3_12B_it_fp4_mixed.safetensors

wget -P models/latent_upscale_models/ https://huggingface.co/Lightricks/LTX-2/resolve/main/ltx-2-spatial-upscaler-x2-1.0.safetensors

wget -P models/loras/ https://huggingface.co/Lightricks/LTX-2/resolve/main/ltx-2-19b-distilled-lora-384.safetensors

wget -P models/loras/ https://huggingface.co/Lightricks/LTX-2-19b-LoRA-Camera-Control-Dolly-Left/resolve/main/ltx-2-19b-lora-camera-control-dolly-left.safetensors
```

Models for `Qwen Image 2512` Text to Image can be downloaded similarly.

```sh
wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/text_encoders/qwen_2.5_vl_7b_fp8_scaled.safetensors

wget -P models/vae/ https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/vae/qwen_image_vae.safetensors

wget -P models/diffusion_models/ https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/diffusion_models/qwen_image_2512_fp8_e4m3fn.safetensors

wget -P models/loras/ https://huggingface.co/lightx2v/Qwen-Image-Lightning/resolve/main/Qwen-Image-Lightning-4steps-V1.0.safetensors
```

Models for Flux2 Klein Text to Image 9B can be downloaded similarly.

```sh
wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/flux2-klein-9B/resolve/main/split_files/text_encoders/qwen_3_8b_fp8mixed.safetensors

wget -P models/vae/ https://huggingface.co/Comfy-Org/flux2-dev/resolve/main/split_files/vae/flux2-vae.safetensors

wget -P models/diffusion_models/ https://huggingface.co/black-forest-labs/FLUX.2-klein-base-9b-fp8/resolve/main/flux-2-klein-base-9b-fp8.safetensors

wget -P models/diffusion_models/ https://huggingface.co/black-forest-labs/FLUX.2-klein-9b-fp8/resolve/main/flux-2-klein-9b-fp8.safetensors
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