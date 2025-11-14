# Azure IaC Lab – Raspberry Pi Docker

Terraform-managed Azure infrastructure deployed from a Raspberry Pi 5 Docker container. Demonstrates hybrid cloud IaC patterns using the same management server for both on-premises (Proxmox) and cloud (Azure) infrastructure.

## Overview

This repository contains the Azure component of a hybrid cloud Infrastructure as Code lab. The complete setup manages:
- **8 VMs on Proxmox** (self-hosted Dell Optiplex 9010)
- **1 VM on Azure** (B1s free tier)
- **All from a single Raspberry Pi 5** (Dockerized VS Code)

**Cost:** £0.00 within Azure Free Trial limits

## Quick Start

### Prerequisites

```bash
# Inside Raspberry Pi Docker container (linuxserver/code-server)
apt update && apt install -y ca-certificates curl gnupg unzip

# Install Azure CLI
curl -sL https://aka.ms/InstallAzureCLIDeb | bash

# Install Terraform (ARM64 for Raspberry Pi)
wget https://releases.hashicorp.com/terraform/1.9.5/terraform_1.9.5_linux_arm64.zip
unzip terraform_*.zip && mv terraform /usr/local/bin/

# Generate RSA SSH key (Azure requirement - ed25519 not supported)
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_azure -N ""
```

### Azure Login

```bash
# Device code login (opens browser on your MacBook)
az login --use-device-code

# Set subscription (replace with your subscription ID)
az account set --subscription cd33285c-0704-475a-ba7a-87de377a329f

# Verify
az account show --output table
```

### Deploy

```bash
cd terraform
terraform init
terraform plan
terraform apply -auto-approve
```

**Deployment time:** ~2-3 minutes

**Output:**
```
public_ip = "51.142.199.97"
ssh = "ssh -i ~/.ssh/id_rsa_azure azureuser@51.142.199.97"
```

### Connect

```bash
ssh -i ~/.ssh/id_rsa_azure azureuser@$(terraform output -raw public_ip)
```

You're in! 🎉

```
Welcome to Ubuntu 20.04.6 LTS (GNU/Linux 5.15.0-1089-azure x86_64)

azureuser@pi-ubuntu-01:~$ 
```

### Clean Up

**IMPORTANT:** Always destroy resources to stay within free tier

```bash
terraform destroy -auto-approve
```

**Destroy time:** ~5-10 minutes (removes all 9 resources)

---

## Architecture

### Infrastructure Components

```
┌─────────────────────────────────────┐
│  Azure (UK South Region)            │
│                                     │
│  Resource Group: pi-rg              │
│  ├── Virtual Network (10.0.0.0/16)  │
│  │   └── Subnet (10.0.1.0/24)       │
│  ├── Public IP (Standard SKU)       │
│  ├── Network Interface               │
│  ├── Network Security Group          │
│  │   └── SSH Rule (port 22)         │
│  └── Virtual Machine                │
│      ├── Size: Standard_B1s         │
│      ├── OS: Ubuntu 20.04 LTS       │
│      └── Disk: 30GB StandardSSD     │
└─────────────────────────────────────┘
```

### VM Specifications

| Component | Value |
|-----------|-------|
| **Size** | Standard_B1s (1 vCPU, 1 GiB RAM) |
| **OS** | Ubuntu 20.04 LTS (Focal Fossa) |
| **Image** | Canonical:0001-com-ubuntu-server-focal:20_04-lts-gen2:latest |
| **Storage** | 30GB StandardSSD_LRS |
| **Network** | Standard SKU Public IP + NSG |
| **Region** | UK South |
| **Authentication** | RSA SSH key (password disabled) |

---

## Cost Breakdown

### Azure Free Tier Limits

| Resource | Free Tier | Our Usage | Status |
|----------|-----------|-----------|--------|
| **B1s VM** | 750 hours/month (12 months) | Deploy on-demand | ✅ Free |
| **Storage** | 64GB managed disk (12 months) | 30GB | ✅ Free |
| **Public IP** | Included with VM hours | 1 Standard SKU | ✅ Free |
| **Outbound Data** | 15GB/month | <1GB | ✅ Free |
| **NSG** | Unlimited | 1 | ✅ Free |

**Total Monthly Cost:** £0.00 (within free tier)

**Key:** Destroy resources when not in use to conserve the 750-hour limit (deploy for learning, destroy after session).

---

## Key Features

### Terraform-Managed Infrastructure

✅ **All resources in code** - No manual Azure Portal clicking  
✅ **Idempotent** - Run apply multiple times safely  
✅ **Complete destroy** - No orphaned resources  
✅ **Version controlled** - Git-managed infrastructure  
✅ **Repeatable** - Rebuild identical infrastructure anytime

### Security Best Practices

✅ **NSG with minimal rules** - Only port 22 (SSH)  
✅ **Password authentication disabled** - SSH key only  
✅ **RSA 4096-bit key** - Strong encryption  
✅ **Standard SKU Public IP** - Enhanced security features  
✅ **Latest Ubuntu LTS** - Security patches up-to-date

### Hybrid Cloud Ready

✅ **Same management plane** - Raspberry Pi manages Proxmox + Azure  
✅ **Consistent workflow** - Same Terraform/Ansible patterns  
✅ **Portable skills** - Learn once, deploy anywhere  
✅ **Cost comparison** - Compare self-hosted vs cloud

---

## File Structure

```
azure-iac-lab/
├── README.md              # This file
└── terraform/
    └── main.tf           # Complete infrastructure definition
```

### main.tf Sections

```hcl
terraform {}              # Provider configuration
resource "azurerm_resource_group" {}  # Resource Group
resource "azurerm_virtual_network" {}  # VNet + Subnet
resource "azurerm_public_ip" {}       # Standard SKU Public IP
resource "azurerm_network_interface" {}  # NIC
resource "azurerm_network_security_group" {}  # NSG
resource "azurerm_network_interface_security_group_association" {}  # NSG Association
resource "azurerm_network_security_rule" {}  # SSH Rule
resource "azurerm_linux_virtual_machine" {}  # B1s Ubuntu VM
output "public_ip" {}     # Display public IP
output "ssh" {}           # Display SSH command
```

---

## Troubleshooting

### Common Issues

#### ❌ "ssh-ed25519 SSH key is not supported"

**Cause:** Azure only accepts RSA keys

**Fix:**
```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_azure -N ""
```

---

#### ❌ "IPv4BasicSkuPublicIpCountLimitReached"

**Cause:** Azure Free Trial limits Basic SKU Public IPs to 0 in UK South

**Fix:** Already configured correctly - we use Standard SKU:
```hcl
resource "azurerm_public_ip" "pi" {
  allocation_method = "Static"
  sku              = "Standard"  # ← Must be Standard
}
```

---

#### ❌ "PlatformImageNotFound: Canonical:UbuntuServer:22_04-lts-gen2"

**Cause:** Image not available in UK South for free tier

**Fix:** Already configured correctly - we use:
```hcl
source_image_reference {
  offer = "0001-com-ubuntu-server-focal"  # ← Correct offer
  sku   = "20_04-lts-gen2"
}
```

---

#### ❌ SSH connection refused

**Cause:** NSG not allowing port 22

**Verify:**
```bash
az network nsg rule list --resource-group pi-rg --nsg-name pi-nsg --output table
```

**Expected:**
```
Name       Priority  SourcePortRange  DestinationPortRange  Protocol  Access
---------  --------  ---------------  --------------------  --------  ------
AllowSSH   100       *                22                    Tcp       Allow
```

---

#### ❌ Resource group won't delete

**Cause:** Orphaned resources created via `az cli` (not Terraform)

**Fix:**
```bash
# List all resources
az resource list --resource-group pi-rg --output table

# Delete orphans manually
az network nsg delete --resource-group pi-rg --name <orphan-nsg-name>

# Retry Terraform destroy
terraform destroy -auto-approve
```

**Prevention:** Always use Terraform, never `az cli` for resource creation.

---

## Learning Path

### What You've Learned

✅ Azure CLI installation and authentication  
✅ Terraform Azure provider configuration  
✅ Azure networking (VNet, Subnet, NSG, Public IP)  
✅ B1s VM deployment (free tier)  
✅ SSH key management (RSA for Azure)  
✅ Complete infrastructure lifecycle (create/destroy)  
✅ Hybrid cloud management patterns

### Next Steps

1. **Add Ansible Configuration**
   - Install packages (nginx, MySQL)
   - Deploy applications
   - Manage configuration

2. **Deploy MySQL with Persistent Disk**
   - Add data disk (managed disk)
   - Mount to /var/lib/mysql
   - Test immutable infrastructure pattern

3. **Kubernetes on Azure**
   - Deploy AKS (Azure Kubernetes Service)
   - Compare with K3s on Proxmox
   - Multi-cloud workload deployment

4. **Monitoring & Observability**
   - Azure Monitor
   - Log Analytics
   - Application Insights

5. **CI/CD Integration**
   - GitHub Actions
   - Deploy on commit
   - Automated testing

---

## Related Resources

### Documentation

- **Terraform Azure Provider:** https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs
- **Azure CLI:** https://learn.microsoft.com/en-us/cli/azure/
- **Azure Free Tier:** https://azure.microsoft.com/en-us/pricing/free-services/
- **Ubuntu on Azure:** https://ubuntu.com/azure

### Related Repositories

- **Proxmox IaC Lab:** https://github.com/caspargibilaro/proxmox-iac-lab
  - 8 VMs (Ubuntu, Windows, K3s, MySQL)
  - Immutable infrastructure patterns
  - Disaster recovery testing
  - Complete v9.0 documentation

### Certifications

- **Azure Fundamentals (AZ-900):** https://learn.microsoft.com/en-us/certifications/azure-fundamentals/
- **Terraform Associate:** https://www.hashicorp.com/certification/terraform-associate

---

## Support

### Getting Help

- **Issues:** Open an issue in this repository
- **Discussions:** Use GitHub Discussions
- **Contact:** caspar.gibilaro@gmail.com

### Contributing

Feel free to fork, modify, and submit PRs! This is a learning project - all improvements welcome.

---

## License

Educational use - free to use, modify, and share with attribution.

---

## Acknowledgments

- **Microsoft Azure** for free tier learning opportunities
- **Terraform** by HashiCorp for infrastructure as code
- **Canonical** for Ubuntu on Azure
- **The r/homelab community** for inspiration
- **Claude AI** for documentation assistance

---

**🚀 You're now running hybrid cloud IaC from a Raspberry Pi!**

Check out the [full v9.0 documentation](https://github.com/caspargibilaro/proxmox-iac-lab) for the complete Proxmox + Azure hybrid cloud guide.
