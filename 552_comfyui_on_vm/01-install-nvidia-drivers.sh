#!/bin/bash
# Fail fast so Run Command reports errors instead of silently succeeding
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
APT_OPTS="-y -o DPkg::Lock::Timeout=600"

################################
### 1. Install CUDA Drivers
################################

# 0. Wait for cloud-init to finish: it configures the Ubuntu apt sources at first boot.
#    Running apt before that results in "Unable to locate package ubuntu-drivers-common".
cloud-init status --wait || true

# 1. Install ubuntu-drivers utility:
sudo apt-get update -o DPkg::Lock::Timeout=600
sudo env DEBIAN_FRONTEND=noninteractive apt-get install $APT_OPTS ubuntu-drivers-common

# 2. Install the latest NVIDIA drivers:
sudo env DEBIAN_FRONTEND=noninteractive ubuntu-drivers install

# Make sure the driver was actually installed
if ! command -v nvidia-smi > /dev/null; then
  echo "ERROR: NVIDIA driver installation failed (nvidia-smi not found)" >&2
  exit 1
fi

# 3. Download and install the CUDA toolkit from NVIDIA:
wget -q -O cuda-keyring_1.1-1_all.deb https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2604/x86_64/cuda-keyring_1.1-1_all.deb
sudo dpkg -i cuda-keyring_1.1-1_all.deb
sudo apt-get update -o DPkg::Lock::Timeout=600
sudo env DEBIAN_FRONTEND=noninteractive apt-get install $APT_OPTS cuda-toolkit-13-3

# Load the driver. The image can be older than the latest kernel, in which case ubuntu-drivers
# installs the module for that newer kernel and only a reboot can load it.
if ! { sudo modprobe nvidia && nvidia-smi; }; then
  latest_kernel=$(ls /lib/modules | grep -E '^[0-9]' | sort -V | tail -n 1)
  if [ "$latest_kernel" = "$(uname -r)" ] || ! modinfo -k "$latest_kernel" nvidia > /dev/null 2>&1; then
    echo "ERROR: NVIDIA driver is not usable, and a reboot would not fix it." >&2
    exit 1
  fi
  # Delay the reboot so this Run Command can report success first.
  echo "NVIDIA module is installed for kernel $latest_kernel (running $(uname -r)): rebooting in 1 minute."
  sudo shutdown -r +1 "Rebooting to load the NVIDIA driver"
fi

# [Optional] 5. Verify that the GPU is correctly recognized (after reboot):
# nvidia-smi

# [Optional] 6. We recommend that you periodically update NVIDIA drivers after deployment.
# sudo apt-get update
# sudo apt-get full-upgrade -y
