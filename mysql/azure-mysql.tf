terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {
    virtual_machine {
      delete_os_disk_on_deletion     = true
      graceful_shutdown              = false
      skip_shutdown_and_force_delete = false
    }
  }
}

# ========================================
# Resource Group
# ========================================
resource "azurerm_resource_group" "mysql" {
  name     = "mysql-immutable-rg"
  location = "uksouth"
}

# ========================================
# Virtual Network
# ========================================
resource "azurerm_virtual_network" "mysql" {
  name                = "mysql-vnet"
  address_space       = ["10.1.0.0/16"]
  location            = azurerm_resource_group.mysql.location
  resource_group_name = azurerm_resource_group.mysql.name
}

resource "azurerm_subnet" "mysql" {
  name                 = "mysql-subnet"
  resource_group_name  = azurerm_resource_group.mysql.name
  virtual_network_name = azurerm_virtual_network.mysql.name
  address_prefixes     = ["10.1.1.0/24"]
}

# ========================================
# Public IP (Standard SKU)
# ========================================
resource "azurerm_public_ip" "mysql" {
  name                = "mysql-pip"
  location            = azurerm_resource_group.mysql.location
  resource_group_name = azurerm_resource_group.mysql.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# ========================================
# Network Security Group
# ========================================
resource "azurerm_network_security_group" "mysql" {
  name                = "mysql-nsg"
  location            = azurerm_resource_group.mysql.location
  resource_group_name = azurerm_resource_group.mysql.name
}

# SSH Access Rule
resource "azurerm_network_security_rule" "ssh" {
  name                        = "AllowSSH"
  priority                    = 100
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "22"
  source_address_prefix       = "*"
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.mysql.name
  network_security_group_name = azurerm_network_security_group.mysql.name
}

# MySQL Access Rule (for testing - restrict in production!)
resource "azurerm_network_security_rule" "mysql" {
  name                        = "AllowMySQL"
  priority                    = 110
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "3306"
  source_address_prefix       = "*"
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.mysql.name
  network_security_group_name = azurerm_network_security_group.mysql.name
}

# ========================================
# Network Interface
# ========================================
resource "azurerm_network_interface" "mysql" {
  name                = "mysql-nic"
  location            = azurerm_resource_group.mysql.location
  resource_group_name = azurerm_resource_group.mysql.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.mysql.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.mysql.id
  }
}

resource "azurerm_network_interface_security_group_association" "mysql" {
  network_interface_id      = azurerm_network_interface.mysql.id
  network_security_group_id = azurerm_network_security_group.mysql.id
}

# ========================================
# Persistent Data Disk (Survives VM Destroy)
# ========================================
resource "azurerm_managed_disk" "mysql_data" {
  name                 = "mysql-data-disk"
  location             = azurerm_resource_group.mysql.location
  resource_group_name  = azurerm_resource_group.mysql.name
  storage_account_type = "StandardSSD_LRS"
  create_option        = "Empty"
  disk_size_gb         = 10

}

# ========================================
# Virtual Machine (B1s - Free Tier)
# ========================================
resource "azurerm_linux_virtual_machine" "mysql" {
  name                = "azure-mysql-01"
  resource_group_name = azurerm_resource_group.mysql.name
  location            = azurerm_resource_group.mysql.location
  size                = "Standard_B1s"
  admin_username      = "azureuser"

  network_interface_ids = [azurerm_network_interface.mysql.id]

  disable_password_authentication = true

  admin_ssh_key {
    username   = "azureuser"
    public_key = file("~/.ssh/id_rsa_azure.pub")
  }

  # OS Disk (30GB - Disposable)
  os_disk {
    name                 = "mysql-os-disk"
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-focal"
    sku       = "20_04-lts-gen2"
    version   = "latest"
  }
}

# ========================================
# Attach Persistent Data Disk
# ========================================
resource "azurerm_virtual_machine_data_disk_attachment" "mysql_data" {
  managed_disk_id    = azurerm_managed_disk.mysql_data.id
  virtual_machine_id = azurerm_linux_virtual_machine.mysql.id
  lun                = 0
  caching            = "ReadWrite"
}

# ========================================
# Outputs
# ========================================
output "public_ip" {
  value       = azurerm_public_ip.mysql.ip_address
  description = "Public IP address of MySQL VM"
}

output "ssh_command" {
  value       = "ssh -i ~/.ssh/id_rsa_azure azureuser@${azurerm_public_ip.mysql.ip_address}"
  description = "SSH connection command"
}

output "mysql_connect" {
  value       = "mysql -h ${azurerm_public_ip.mysql.ip_address} -u root -p"
  description = "MySQL connection command (after Ansible configuration)"
}

output "next_steps" {
  value = <<-EOT
  
  Azure MySQL Immutable Infrastructure Deployed!
  =============================================
  
  Public IP: ${azurerm_public_ip.mysql.ip_address}
  
  Next Steps:
  1. Test SSH connection:
     ${format("ssh -i ~/.ssh/id_rsa_azure azureuser@%s", azurerm_public_ip.mysql.ip_address)}
  
  2. Create Ansible inventory file (inventory.ini):
     [azure_mysql]
     azure-mysql-01 ansible_host=${azurerm_public_ip.mysql.ip_address} ansible_user=azureuser ansible_ssh_private_key_file=~/.ssh/id_rsa_azure
  
  3. Test Ansible connectivity:
     ansible -i inventory.ini azure_mysql -m ping
  
  4. Run MySQL setup playbook:
     ansible-playbook -i inventory.ini azure-mysql-immutable.yml
  
  5. Test disaster recovery:
     ./test-azure-mysql-dr.sh
  
  Data Disk: ${azurerm_managed_disk.mysql_data.name} (10GB)
  Status: PROTECTED - Will survive VM destruction
  EOT
}
