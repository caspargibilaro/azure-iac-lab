# Azure IaC Lab – Raspberry Pi Docker

![Status](https://img.shields.io/badge/status-active-success.svg)
![Version](https://img.shields.io/badge/version-10.0-blue.svg)
![Cost](https://img.shields.io/badge/cost-%C2%A30.00-brightgreen.svg)
![Platform](https://img.shields.io/badge/platform-Azure-blue.svg)

Terraform-managed Azure infrastructure deployed from a Raspberry Pi 5 Docker container. Demonstrates hybrid cloud IaC patterns using the same management server for both on-premises (Proxmox) and cloud (Azure) infrastructure.

---

## 🎉 V10.0: Azure MySQL Immutable Infrastructure

**NEW: Enterprise-grade disaster recovery with persistent data!**

Complete MySQL deployment on Azure with:
- ✅ **Zero data loss** - Validated with automated testing
- ✅ **Sub-7-minute recovery** - Complete VM rebuild
- ✅ **Dual-disk architecture** - OS disk (disposable) + Data disk (persistent)
- ✅ **Automated DR testing** - 7-phase validation script
- ✅ **£0.00 cost** - Within Azure Free Tier

**See:** [`mysql/` directory](mysql/) for complete deployment guide

---

## 📂 Repository Structure

```
azure-iac-lab/
├── README.md                    # This file
├── terraform/                   # Simple B1s test VM (v9.0)
│   └── main.tf
└── mysql/                       # MySQL immutable infrastructure (v10.0)
    ├── README.md                # Complete deployment guide
    ├── azure-mysql.tf           # Terraform configuration
    ├── azure-mysql-immutable.yml # Ansible playbook
    ├── test-azure-mysql-dr.sh   # Automated DR test
    └── inventory.ini            # Created during deployment
```

---

## 🚀 Quick Start

### Option 1: Simple Test VM (v9.0)

Deploy a basic B1s Ubuntu VM to test Azure:

```bash
cd terraform
terraform init
terraform apply -auto-approve

# Connect
ssh -i ~/.ssh/id_rsa_azure azureuser@$(terraform output -raw public_ip)

# Cleanup
terraform destroy -auto-approve
```

### Option 2: MySQL with Immutable Infrastructure (v10.0)

Deploy MySQL with persistent data that survives VM destruction:

```bash
cd mysql
terraform init
terraform apply -auto-approve

# Configure MySQL
export VM_IP=$(terraform output -raw public_ip)
cat > inventory.ini << EOF
[azure_mysql]
azure-mysql-01 ansible_host=${VM_IP} ansible_user=azureuser ansible_ssh_private_key_file=~/.ssh/id_rsa_azure
EOF

ansible-playbook -i inventory.ini azure-mysql-immutable.yml

# Test disaster recovery
./test-azure-mysql-dr.sh

# Cleanup (see mysql/README.md for details)
```

---

## 🏗️ What's Deployed

### Simple Test VM (terraform/)

| Resource | Type | Purpose |
|----------|------|---------|
| Resource Group | pi-rg | Container for all resources |
| Virtual Network | 10.0.0.0/16 | Network isolation |
| Public IP | Standard SKU | SSH access |
| NSG | SSH (port 22) | Security |
| VM | B1s Ubuntu 20.04 | Test instance |

**Cost:** £0 (within 750h/month free tier)

### MySQL Infrastructure (mysql/)

| Resource | Type | Purpose |
|----------|------|---------|
| Resource Group | mysql-immutable-rg | Container |
| Virtual Network | 10.1.0.0/16 | Network |
| Public IP | Standard SKU | SSH + MySQL access |
| NSG | SSH (22) + MySQL (3306) | Security |
| VM | B1s Ubuntu 20.04 | MySQL server |
| OS Disk | 30GB StandardSSD | Operating system (disposable) |
| Data Disk | 10GB StandardSSD | MySQL data (persistent) |

**Cost:** £0 (within free tier)

---

## 🎯 Key Features

### Immutable Infrastructure Pattern

The MySQL deployment demonstrates:

- **Disposable VMs** - Entire VM can be destroyed and rebuilt
- **Persistent Data** - Data survives on separate managed disk
- **Automated Recovery** - Ansible reconfigures everything
- **Zero Data Loss** - Validated with test records
- **Terraform Lifecycle Rules** - `prevent_destroy` protects data disk

**Architecture:**

```
┌─────────────────────────────────────────┐
│ azure-mysql-01 (B1s VM)                 │
│                                         │
│ ┌──────────────┐  ┌──────────────────┐ │
│ │ OS Disk      │  │ Data Disk        │ │
│ │ 30GB SSD     │  │ 10GB SSD         │ │
│ │              │  │                  │ │
│ │ DISPOSABLE   │  │ PERSISTENT       │ │
│ │              │  │ prevent_destroy  │ │
│ └──────────────┘  └──────────────────┘ │
└─────────────────────────────────────────┘
```

### Automated Disaster Recovery Testing

The `test-azure-mysql-dr.sh` script validates:

1. ✅ Creates test database with 3 records
2. ✅ Destroys VM completely (OS disk deleted)
3. ✅ Recreates VM from scratch
4. ✅ Handles SSH host key changes
5. ✅ Reconfigures MySQL via Ansible
6. ✅ Verifies all 3 records survived

**Recovery Time:** 5-7 minutes with zero data loss

---

## 📋 Prerequisites

### On Your Raspberry Pi Docker Container

```bash
# Install Azure CLI
curl -sL https://aka.ms/InstallAzureCLIDeb | bash

# Install Terraform (ARM64)
wget https://releases.hashicorp.com/terraform/1.9.5/terraform_1.9.5_linux_arm64.zip
unzip terraform_*.zip && mv terraform /usr/local/bin/

# Install Ansible
apt update && apt install -y ansible
pip3 install pymysql

# Generate RSA SSH key (Azure requirement)
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_azure -N ""
```

### Azure Account Setup

```bash
# Login to Azure
az login --use-device-code

# Set your subscription
az account set --subscription <YOUR_SUBSCRIPTION_ID>

# Verify
az account show --output table
```

---

## 🎓 What You'll Learn

### Azure-Specific Skills

- **Managed Disks** - Lifecycle management and persistence
- **Network Security Groups** - Terraform-managed firewall rules
- **Public IP Types** - Standard vs Basic SKU
- **Resource Groups** - Organization and cleanup
- **Azure CLI** - Automation and scripting
- **Free Tier Management** - Cost optimization

### IaC Patterns

- **Terraform Multi-Provider** - Manage Proxmox + Azure
- **Lifecycle Rules** - `prevent_destroy` for data protection
- **State Management** - Separate states per environment
- **Output Variables** - Dynamic configuration
- **Resource Dependencies** - Proper ordering

### DevOps Practices

- **Idempotent Configuration** - Ansible playbooks that work on re-runs
- **Automated Testing** - DR validation scripts
- **Infrastructure Testing** - Validate complete workflows
- **Documentation as Code** - Comprehensive guides
- **Version Control** - Git workflow best practices

---

## 🔧 Architecture Decisions

### Why Separate Directories?

- **`terraform/`** - Quick Azure testing (simple VM)
- **`mysql/`** - Complex pattern (immutable infrastructure)
- Each has separate Terraform state
- Clean separation of concerns
- Easy to understand and maintain

### Why `/dev/sdc` for Data Disk?

Azure reserves `/dev/sdb` for temporary storage. Data disks appear as:
- `/dev/sdc` - First data disk (LUN 0)
- `/dev/sdd` - Second data disk (LUN 1)
- etc.

This differs from Proxmox where data disks are `/dev/sdb`.

### Why Standard SKU Public IP?

Azure Free Trial has quota limitations:
- Basic SKU Public IPs: 0 available
- Standard SKU Public IPs: Within free tier limits
- Standard SKU required for deployment

---

## 💰 Cost Management

### Azure Free Tier Limits

**12-Month Free Services:**
- 750 hours/month B1s VM
- 64GB managed disk storage
- 15GB outbound data transfer

**Always Free:**
- First 5GB blob storage
- 10 web/mobile/API apps
- 1M Azure Functions requests

### Current Usage

| Service | Usage | Free Limit | Status |
|---------|-------|------------|--------|
| B1s VM | ~15 hours (testing) | 750h/month | ✅ Safe |
| Storage | 40GB (OS + data) | 64GB | ✅ Safe |
| Bandwidth | <1GB | 15GB/month | ✅ Safe |

**Total Cost:** £0.00 ✅

---

## 📊 Performance Metrics

### Deployment Times

- **Simple VM:** 2-3 minutes
- **MySQL VM:** 2-3 minutes
- **Ansible Config:** 2-3 minutes (first run)
- **Ansible Config:** 1-2 minutes (subsequent)

### Disaster Recovery

- **VM Destruction:** 30-45 seconds
- **VM Recreation:** 2-3 minutes
- **Ansible Reconfig:** 2-3 minutes
- **Total DR Time:** 5-7 minutes

### Comparison: Proxmox vs Azure

| Metric | Proxmox | Azure |
|--------|---------|-------|
| Deploy Time | 2-3 min | 2-3 min |
| DR Time | 5-6 min | 5-7 min |
| Cost/Month | £0 (self-hosted) | £0 (free tier) |
| Complexity | Medium | Medium |

**Conclusion:** Comparable performance, both cost-free for learning!

---

## 🐛 Troubleshooting

### Common Issues

**Issue: "ssh-ed25519 SSH key is not supported"**
```bash
# Solution: Use RSA keys
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_azure -N ""
```

**Issue: "IPv4BasicSkuPublicIpCountLimitReached"**
```bash
# Solution: Use Standard SKU
# In Terraform: sku = "Standard", allocation_method = "Static"
```

**Issue: "MySQL won't start after rebuild"**
```bash
# Solution: Remove lost+found directory
ssh -i ~/.ssh/id_rsa_azure azureuser@<IP>
sudo rm -rf /var/lib/mysql/lost+found
sudo mysqld --initialize-insecure --user=mysql
sudo systemctl start mysql
```

**Issue: "SSH host key verification failed"**
```bash
# Solution: Remove old host key
ssh-keygen -f ~/.ssh/known_hosts -R <VM_IP>
```

See [mysql/README.md](mysql/README.md) for complete troubleshooting guide.

---

## 📖 Documentation

### Complete Guides

- **[MySQL Deployment Guide](mysql/README.md)** - Complete MySQL setup and DR testing
- **[Proxmox Lab](https://github.com/caspargibilaro/proxmox-iac-lab)** - On-premises infrastructure
- **[V10.0 Documentation](https://github.com/caspargibilaro/proxmox-iac-lab/blob/main/Proxmox%20%2B%20Terraform%20%2B%20Ansible%20IaC%20Lab%20V10.pdf)** - Complete hybrid cloud guide

### Quick References

- **Terraform Azure Provider:** https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs
- **Azure CLI Reference:** https://docs.microsoft.com/en-us/cli/azure/
- **Azure Free Tier:** https://azure.microsoft.com/en-us/pricing/free-services/

---

## 🎯 Next Steps

### Expand Your Azure Skills

1. **Multi-Region Deployment** - UK South + North Europe
2. **Database Replication** - MySQL replication across regions
3. **Azure Kubernetes Service (AKS)** - Managed Kubernetes
4. **Azure DevOps** - CI/CD pipelines
5. **Azure Monitor** - Observability and alerting
6. **Azure Key Vault** - Secrets management

### Learning Paths

- **AZ-900:** Azure Fundamentals
- **AZ-104:** Azure Administrator
- **AZ-305:** Azure Solutions Architect
- **Terraform Associate:** HashiCorp certification

---

## 🤝 Related Projects

- **[Proxmox IaC Lab](https://github.com/caspargibilaro/proxmox-iac-lab)** - On-premises infrastructure with K3s, MySQL, Windows VMs
- **Hybrid Cloud Management** - Single Raspberry Pi managing both Proxmox and Azure
- **Version History** - V1.0 (basic VMs) → V10.0 (hybrid cloud DR)

---

## 📄 License

Educational use - free to use, modify, and share with attribution.

---

## �� Acknowledgments

- **Microsoft Azure** - Free tier learning opportunities
- **HashiCorp** - Terraform platform
- **Red Hat** - Ansible automation
- **r/azure** - Community support
- **Claude AI (Anthropic)** - Assistance with v9.0 and v10.0 development

---

## 📞 Contact

**Author:** Caspar Gibilaro  
**Email:** caspar.gibilaro@gmail.com  
**GitHub:** [@caspargibilaro](https://github.com/caspargibilaro)

---

## ⭐ Project Highlights

**What Makes This Special:**

- ✅ Complete hybrid cloud management from Raspberry Pi
- ✅ Zero cost learning environment (Azure Free Tier)
- ✅ Production-grade patterns (immutable infrastructure)
- ✅ Automated disaster recovery with validation
- ✅ Comprehensive documentation
- ✅ Version controlled and reproducible

**From v9.0 to v10.0:**
- Started with simple test VM
- Evolved to enterprise DR patterns
- Validated zero data loss scenarios
- Documented every step
- Maintained £0.00 cost

---

**Built with ❤️ on a Raspberry Pi 5**

*Demonstrating that enterprise-grade cloud infrastructure can be learned and practiced at zero cost.*
