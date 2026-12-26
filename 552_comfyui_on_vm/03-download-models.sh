#!/bin/bash
set -euo pipefail

# Resume partial files on re-runs (e.g. after a Spot eviction) instead of saving duplicates like model.safetensors.1.
wget() { command wget --continue --no-verbose "$@"; }

# if folder doesn't exist create it
mkdir -p /root/comfy/ComfyUI/

cd /root/comfy/ComfyUI/

# if folder doesn't exist create it
mkdir -p models/text_encoders models/vae models/diffusion_models models/loras

########################################################
# Download the Z-Image-Turbo Text to Image components
########################################################

# 1. text encoder
wget -P models/text_encoders/ \
  https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/text_encoders/qwen_3_4b.safetensors

# 2. VAE
wget -P models/vae/ \
  https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/vae/ae.safetensors

# 3. diffusion model
wget -P models/diffusion_models/ \
  https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/diffusion_models/z_image_turbo_bf16.safetensors

# 4. Lora
wget -P models/loras/ \
  https://huggingface.co/tarn59/pixel_art_style_lora_z_image_turbo/resolve/main/pixel_art_style_z_image_turbo.safetensors
  
# comfy model download --relative-path models/text_encoders/ --filename qwen_3_4b.safetensors --url https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/text_encoders/qwen_3_4b.safetensors

# comfy model download --relative-path models/vae --filename ae.safetensors --url https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/vae/ae.safetensors

# comfy model download --relative-path models/diffusion_models/ --filename z_image_turbo_bf16.safetensors --url https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/diffusion_models/z_image_turbo_bf16.safetensors

# comfy model download --relative-path models/loras/ --filename pixel_art_style_z_image_turbo.safetensors --url https://huggingface.co/tarn59/pixel_art_style_lora_z_image_turbo/resolve/main/pixel_art_style_z_image_turbo.safetensors

################################################
# Download Wan 2.2 Text to Video components
################################################

# 1. text encoder
wget -P models/text_encoders/ \
  https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors

# 2. VAE
wget -P models/vae/ \
  https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/vae/wan_2.1_vae.safetensors

# 3. diffusion model (low noise)
wget -P models/diffusion_models/ \
  https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/diffusion_models/wan2.2_t2v_low_noise_14B_fp8_scaled.safetensors

# 4. diffusion model (high noise)
wget -P models/diffusion_models/ \
  https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/diffusion_models/wan2.2_t2v_high_noise_14B_fp8_scaled.safetensors

# 5. Lora (high noise)
wget -P models/loras/ \
  https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras/wan2.2_t2v_lightx2v_4steps_lora_v1.1_high_noise.safetensors

# 6. Lora (low noise) – filename inferred from URL
wget -P models/loras/ \
  https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras/wan2.2_t2v_lightx2v_4steps_lora_v1.1_low_noise.safetensors

################################################
# Download Wan 2.2 Image to Video components
################################################

# The text encoder and VAE are the same files as for Text to Video above.

wget -P models/diffusion_models/ \
  https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/diffusion_models/wan2.2_i2v_low_noise_14B_fp8_scaled.safetensors

wget -P models/diffusion_models/ \
  https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/diffusion_models/wan2.2_i2v_high_noise_14B_fp8_scaled.safetensors

wget -P models/loras/ \
  https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras/wan2.2_i2v_lightx2v_4steps_lora_v1_low_noise.safetensors

wget -P models/loras/ \
  https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/main/split_files/loras/wan2.2_i2v_lightx2v_4steps_lora_v1_high_noise.safetensors

######################################################
# Download QWEN Image 2512 Text to Image components
######################################################

wget -P models/text_encoders/ \
  https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/text_encoders/qwen_2.5_vl_7b_fp8_scaled.safetensors

wget -P models/vae/ \
  https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/vae/qwen_image_vae.safetensors

wget -P models/diffusion_models/ \
  https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/diffusion_models/qwen_image_2512_fp8_e4m3fn.safetensors

wget -P models/loras/ \
  https://huggingface.co/lightx2v/Qwen-Image-Lightning/resolve/main/Qwen-Image-Lightning-4steps-V1.0.safetensors

# The Qwen Image 2512 template needs the 2512 version of the Lightning LoRA.
wget -P models/loras/ \
  https://huggingface.co/lightx2v/Qwen-Image-2512-Lightning/resolve/main/Qwen-Image-2512-Lightning-4steps-V1.0-fp32.safetensors

# ######################################################
# # Download Flux 2 Klein Text to Image components
# ######################################################

# wget -P models/text_encoders/ https://huggingface.co/Comfy-Org/flux2-klein-9B/resolve/main/split_files/text_encoders/qwen_3_8b_fp8mixed.safetensors

# wget -P models/vae/ https://huggingface.co/Comfy-Org/flux2-dev/resolve/main/split_files/vae/flux2-vae.safetensors

# wget -P models/diffusion_models/ https://huggingface.co/black-forest-labs/FLUX.2-klein-base-9b-fp8/resolve/main/flux-2-klein-base-9b-fp8.safetensors

# wget -P models/diffusion_models/ https://huggingface.co/black-forest-labs/FLUX.2-klein-9b-fp8/resolve/main/flux-2-klein-9b-fp8.safetensors

# #######################################################
# # Download MiniMax Text to Video components
# #######################################################

wget -P models/loras/ \
  https://huggingface.co/lightx2v/Minimax-h3-Turbo/resolve/main/minimax_h3_fl2v_turbo_8step_v1.0_comfyui_bf16.safetensors

wget -P models/vae/ \
  https://huggingface.co/Comfy-Org/MiniMax-H3/resolve/main/vae/minimax_h3_audio_vae_fp32.safetensors

wget -P models/vae/ \
  https://huggingface.co/Comfy-Org/MiniMax-H3/resolve/main/vae/minimax_h3_video_vae_int8_convrot.safetensors

wget -P models/diffusion_models/ \
  https://huggingface.co/Comfy-Org/MiniMax-H3/resolve/main/diffusion_models/minimax_h3_fl2va_pruned_int8_convrot.safetensors

wget -P models/text_encoders/ \
  https://huggingface.co/Comfy-Org/MiniMax-H3/resolve/main/text_encoders/qwen3vl_32b_minimax_h3_nvfp4_awq.safetensors

# The MiniMax H3 template validates this model even when latent upscaling is off.
wget -P models/latent_upscale_models/ \
  https://huggingface.co/Comfy-Org/MiniMax-H3/resolve/main/latent_upscale_models/minimax_h3_latent_upscaler_3d_v1_bf16.safetensors

######################################################
# Download MiniMax H3 Image Text to Image components
######################################################

wget -P models/diffusion_models/ \
  https://huggingface.co/Comfy-Org/MiniMax-H3-Image/resolve/main/diffusion_models/minimax_h3_image_pruned_int8_convrot.safetensors

wget -P models/text_encoders/ \
  https://huggingface.co/Comfy-Org/MiniMax-H3-Image/resolve/main/text_encoders/qwen3vl_32b_minimax_h3_int8_convrot.safetensors

wget -P models/vae/ \
  https://huggingface.co/Comfy-Org/MiniMax-H3-Image/resolve/main/vae/minimax_h3_image_vae_fp16.safetensors

# Used by the template's optional prompt expander.
wget -P models/text_encoders/ \
  https://huggingface.co/Comfy-Org/MiniMax-H3-Image/resolve/main/text_encoders/qwen3.5_9b_w4a8_gptq.safetensors

######################################################
# Download LTX-2.5 Image to Video components
######################################################

wget -P models/text_encoders/ \
  https://huggingface.co/Comfy-Org/gemma-4/resolve/main/text_encoders/gemma4_e2b_it_int8_convrot.safetensors

# The other LTX-2.5 models are gated: accept the license at https://huggingface.co/Lightricks/LTX-2.5
# and pass that account's read token as HF_TOKEN (Terraform variable hf_token).
if [ -n "${HF_TOKEN:-}" ]; then
  for f in \
    text_encoders/gemma4-12b-with-proj-ltx-2.5-comfy-int8-convrot.safetensors \
    diffusion_models/ltx-2.5-22b-distilled-transformer-comfy-int8-convrot.safetensors \
    vae/ltx-2.5-video-vae-bf16.safetensors \
    vae/ltx-2.5-audio-vae-bf16.safetensors \
    latent_upscale_models/ltx-2.5-latent-spatial-upscaler-x2-bf16-1.0.safetensors; do
    if [ -f "models/$f" ]; then continue; fi
    # curl (unlike a token on the command line) keeps HF_TOKEN out of the process list and off the CDN redirect.
    curl -fsSL --retry 5 --create-dirs -C - -H @<(printf 'Authorization: Bearer %s\n' "$HF_TOKEN") \
      -o "models/$f.part" "https://huggingface.co/Lightricks/LTX-2.5/resolve/main/$f" ||
      { echo "ERROR: download failed. Has the HF_TOKEN account accepted the license at https://huggingface.co/Lightricks/LTX-2.5?" >&2; exit 1; }
    mv "models/$f.part" "models/$f"
    echo "Downloaded $f"
  done
else
  echo "HF_TOKEN not set: skipping the gated LTX-2.5 models."
fi
