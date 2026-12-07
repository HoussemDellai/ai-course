# Azure Deployment Plan

> **Status:** Deployed

Generated: 2026-11-29

---

## 1. Project Overview

**Goal:** Deploy the ComfyUI A100 VM in Sweden Central using Ubuntu 26.04 Pro, a managed OS disk, and Spot eviction policy `Deallocate`.

**Path:** Modify Existing

The previous plan was preserved as `.azure/deployment-plan.archive-2026-11-29.md`.

## 2. Requirements

| Attribute | Value |
|-----------|-------|
| Classification | Development / POC |
| Scale | Small: one interactive GPU VM |
| Budget | Cost-optimized: Spot compute; managed-disk storage continues billing while deallocated |
| Subscription | MCAPS-Hybrid-REQ-173361-2026-hodellai (`09c0b1c7-d15c-479f-aca3-6d0f53d89e81`), specified by the user |
| Location | Sweden Central, inherited from the existing Terraform resource group; the requested SKU is Spot-capable there |

## 3. Components Detected

| Component | Type | Technology | Path |
|-----------|------|------------|------|
| ComfyUI GPU VM | Compute workload | Ubuntu, NVIDIA A100, ComfyUI | `551_comfyui_on_vm/infra/` |
| Infrastructure | IaC | Terraform / AzureRM | `551_comfyui_on_vm/infra/*.tf` |
| VM setup | Provisioning scripts | Bash, apt, NVIDIA/CUDA, ComfyUI CLI | `551_comfyui_on_vm/infra/*.sh` |

## 4. Recipe Selection

**Selected:** Terraform

**Rationale:** The existing project is a standalone Terraform configuration and the user requested deploying this configuration.

## 5. Architecture

**Stack:** Single Linux GPU virtual machine

### Service Mapping

| Component | Azure Service | SKU |
|-----------|---------------|-----|
| GPU VM | Microsoft.Compute/virtualMachines | `Standard_NC24ads_A100_v4`, Spot |
| OS storage | Managed OS disk | 1024 GiB `StandardSSD_LRS` |
| Network | VNet, subnet, NSG, NIC, public IP | Existing Terraform-defined resources |
| OS image | Canonical Ubuntu Pro | Offer `ubuntu-26_04-lts`, SKU `pro-minimal`, latest |

### Security and access

- Enable password authentication without an SSH key. The administrator password is a plain-text default for sensitive Terraform variable `admin_password` in `vm_linux.tf`, per user request. Terraform's `sensitive` flag does not protect the value in source, state, or saved plan files; do not commit or share files containing it.
- The NSG allows ComfyUI port 8188 from any source. The user restored this rule, so it remains unchanged. ComfyUI will bind to loopback and use an SSH tunnel; direct public UI access is not enabled by the service binding.
- SSH port 22 is currently allowed from any source. Password authentication on a public SSH endpoint increases brute-force risk; the user's requested authentication method is configured.

### Persistence and Spot behavior

- Use a managed 1024-GiB Standard SSD OS disk instead of an ephemeral OS disk.
- Set Spot eviction policy to `Deallocate`, preserving the VM and managed disk for a later restart when capacity is available.
- The managed disk continues to incur storage charges while the VM is deallocated. Spot capacity and restart availability are not guaranteed.

## 6. Provisioning Limit Checklist

Quota CLI was enabled by registering `Microsoft.Quota`; the following values were checked with `az quota` and Azure Compute/Network usage commands.

| Resource Type | Number to Deploy | Total After Deployment | Limit/Quota | Notes |
|---------------|------------------|------------------------|-------------|-------|
| Microsoft.Compute/virtualMachines (`Standard_NC24ads_A100_v4`, Spot) | 1 | 2 | 25,000 VMs | VM-count quota has room. SKU is available and `LowPriorityCapable=True` in Sweden Central. |
| Spot vCPU quota (`lowPriorityCores`) | 24 vCPUs | 48 vCPUs | 100 vCPUs; current usage 24 | Sufficient; 52 vCPUs remain after deployment. Spot quota applies across VM families. |
| A100 family quota (`StandardNCADSA100v4Family`) | 0 dedicated vCPUs for this Spot VM | 0 dedicated vCPUs | Current dedicated-family limit 0 | Not a Spot blocker: Azure applies standard family quotas to pay-as-you-go/reserved VMs; Spot VMs use the separate `lowPriorityCores` quota. |
| Microsoft.Compute/disks (`StandardSSD_LRS`) | 1 managed OS disk | 1 disk | 50,000 Standard SSD disks | Current usage 0; sufficient disk-count quota. |
| Microsoft.Network/virtualNetworks | 1 | 3 | 1,000 | Current usage 2; sufficient. |
| Microsoft.Network/publicIPAddresses (Standard IPv4) | 1 | 2 | 1,000 | Current Standard IPv4 usage 1; sufficient. |
| Microsoft.Network/networkSecurityGroups | 1 | 5 | 5,000 | Current usage 4; sufficient. |
| Microsoft.Network/networkInterfaces | 1 | 2 | 65,536 | Current usage 1; sufficient. |

**Status:** ✅ Checked quotas are sufficient for this Spot VM. The 100-vCPU Spot limit is currently used at 24; this VM would bring usage to 48. The dedicated A100 family quota is 0 but does not apply to Spot VMs. Actual Spot capacity may still be unavailable at deployment or restart time.

The initial validation found an inherited VM-SKU policy denial. The VM was subsequently deployed outside that initial attempt. The 2026-11-30 recovery applied only Run Command and wait resources against the existing VM; it did not create or replace a VM. Quota model confirmed by [Azure Spot quota documentation](https://learn.microsoft.com/en-us/azure/quotas/spot-quota).

## 7. Execution Checklist

### Phase 1: Planning
- [x] Analyze workspace and existing Terraform configuration
- [x] Confirm target subscription from the user's request
- [x] Select Sweden Central from the existing resource-group configuration and verify SKU availability
- [x] Prepare resource inventory and check available quotas
- [x] Select Terraform recipe
- [x] Verify Spot vCPU quota; no family-quota increase is needed for Spot
- [x] Plan approval: the user explicitly requested deployment with the listed subscription, SKU, OS, and persistence settings

### Phase 2: Execution (after approval; subject to live Spot capacity)
- [x] Change the VM SKU, Ubuntu 26.04 Pro image, managed OS disk, and Spot eviction policy
- [x] Configure password authentication via sensitive Terraform variable default; no SSH key
- [x] Configure ComfyUI to listen on loopback and document SSH-tunnel access; preserve the user's restored NSG rule unchanged
- [x] Format and validate Terraform; review a non-saved plan for creates, updates, or deletes
- [x] Update plan status to `Ready for Validation`

### Phase 3: Validation
- [x] Inspect inherited Azure Policy assignments and record the enforced SKU denial
- [x] Complete azure-validate with all checks passing for the existing-VM recovery
- [x] Confirm plan status is `Validated` before applying

### Phase 4: Deployment
- [x] Apply through azure-deploy after validation; no VM creation or SKU modification
- [x] Verify VM, managed disk type, Spot settings, network exposure, and ComfyUI health
- [x] Update plan status to `Deployed`

## 8. Validation Proof

### 2026-11-30 deployment recovery

- The VM and networking already exist in the requested subscription and Sweden Central; this retry does not create or replace the GPU VM.
- SSH verification confirmed the A100 driver and CUDA toolkit installation completed before the in-script reboot interrupted Run Command reporting.
- Imported the existing driver Run Command into Terraform state instead of deleting it.
- Removed the in-script reboot, added driver loading/verification, extended ComfyUI/model timeouts, and corrected MiniMax download URLs to raw model endpoints with fail-fast download handling.
- The first apply received HTTP 409 because the VM had deallocated again. Started the VM and restored the Terraform-defined SSH rule, which had disappeared from the live NSG.
- The driver update then succeeded. ComfyUI failed because the minimal image lacked Git; added the prerequisite, imported the failed ComfyUI command, and retried.
- Final `terraform apply -input=false -auto-approve`: succeeded, 1 added / 1 changed / 0 destroyed in the final retry (earlier recovery applies imported commands, updated the driver, created the wait, and restored SSH).
- All three Azure Run Commands report `Succeeded`. Model downloads completed in 13m19s.
- Final `terraform plan -input=false -detailed-exitcode`: exit 0, no changes.
- SSH verification: ComfyUI 0.46.0 responds on `127.0.0.1:8188`, PyTorch 2.14.1+cu130 sees the NVIDIA A100 80GB, all 19 safetensors files have valid headers and complete tensor-data lengths (123.6 GiB), and all five diffusion models are visible through the API.
- Live VM settings confirm `Standard_NC24ads_A100_v4`, Spot, `Deallocate`, and an attached `StandardSSD_LRS` managed OS disk. No role assignments or managed identities were changed.

#### All validation checks pass

- [x] Terraform CLI, Azure CLI authentication, init, formatting, validate, plan, and state listing: Bash `validate-terraform.sh` passed every applicable check on 2026-11-30.
- [x] Shell syntax and unresolved-template scan: passed. No `main.tfvars.json` exists.
- [x] Scoped plan: 3 creates (ComfyUI command, download command, wait), 1 in-place driver command update, 0 destroys. No VM, disk, network, or SKU changes; the earlier VM-SKU policy blocker does not apply to a new VM creation in this retry because none is planned. Azure will enforce policy on Run Command writes.
- [x] No application build or RBAC changes required; Terraform validation is the infrastructure build check and role/identity scan found no assignments.

### Historical validation results (2026-11-29; initial deployment blocked)

- [x] Terraform installed; Azure CLI installed and authenticated to the target subscription.
- [x] `terraform init`, `terraform fmt -check`, `terraform validate`, and a non-applied Terraform plan.
- [x] Build verification: this is an infrastructure-only project; Terraform validation and planning are the applicable checks.
- [x] Static RBAC review: no managed identity or role assignment is defined in this Terraform configuration.
- [x] Go-style template-variable scan; no `main.tfvars.json` exists, so its JSON check is not applicable.
- [x] Terraform state listing is not applicable before the first deployment; this project has no existing state file.
- [x] Region/SKU and Ubuntu image validation.
- [x] Azure Policy inspection found an enforced deny for the requested VM SKU.

The bundled `validate-terraform.ps1` preflight reports usage text for every Terraform command because its `Invoke-Tf` function names a parameter `$Args`, which collides with PowerShell's automatic `$args` variable. The equivalent Terraform commands were run directly and passed; this preflight-script issue is external to the project.

Terraform validation proof:

- `terraform fmt -check -recursive`: passed.
- `terraform validate`: passed.
- `terraform plan -input=false`: 14 resources to create, no updates or deletes. The plan was not saved or applied and does not establish Spot capacity.
- `az vm list-skus --location swedencentral --resource-type virtualMachines --size Standard_NC24ads_A100_v4`: found the SKU with no restrictions, 24 vCPUs, `LowPriorityCapable=True`, and `HyperVGenerations=V2`.
- `az vm image show --location swedencentral --urn Canonical:ubuntu-26_04-lts:pro-minimal:26.04.202611100`: image is Active and `hyperVGeneration=V2`; Terraform uses this offer/SKU with `version=latest`.
- Azure quota check: Spot vCPU quota is 100 total, 24 used; the requested 24-vCPU VM would bring usage to 48. The dedicated A100 family quota is not applicable to Spot.
- Azure Policy: `MCAPSGovDenyPolicies` is assigned at management-group scope with `enforcementMode=Default`. `VirtualMachine_SKU_Deny` has effect `Deny`, and its `BlockVMSKUs_N` list contains `standard_nc24ads_a100_v4`, so the requested `Standard_NC24ads_A100_v4` VM is denied. No subscription-scope exemptions were returned; management-group exemption visibility was denied for insufficient access.
- `bash -n 01-install-nvidia-drivers.sh 02-install-comfyui.sh` (Git Bash): passed.
- `terraform state list`: no state file exists, as expected for this first deployment.
- No Azure resources have been created; deployment must not proceed until an authorized policy exemption is granted or the user chooses a permitted SKU.

## 9. Files to Change

| File | Purpose | Status |
|------|---------|--------|
| `551_comfyui_on_vm/infra/vm_linux.tf` | VM SKU, OS image, managed disk, Spot deallocation, sensitive password authentication | Changed |
| `551_comfyui_on_vm/infra/nsg.tf` | Preserve the user's restored ingress rule; unchanged | Restored by user |
| `551_comfyui_on_vm/infra/01-install-nvidia-drivers.sh` | Use Ubuntu 26.04 CUDA repository/toolkit | Changed |
| `551_comfyui_on_vm/infra/02-install-comfyui.sh` | Bind ComfyUI to loopback for SSH-tunnel-only access | Changed |
| `551_comfyui_on_vm/Readme.md` | Document password-authenticated SSH tunnel, secure Terraform input, and Ubuntu 26.04 setup | Changed |
| `.azure/deployment-plan.md` | Current deployment plan and recovery verification | Deployed |
| `.azure/deployment-plan.archive-2026-11-29.md` | Preserved prior plan | Archived |

## 10. Next Steps

> Current: Deployed and verified on 2026-11-30.

Open an SSH tunnel with `ssh -N -L 8188:localhost:8188 azureuser@4.223.134.42`, then browse to `http://localhost:8188`. Keep the tunnel open.
