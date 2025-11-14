terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "pi" {
  name     = "pi-rg"
  location = "uksouth"
}

resource "azurerm_virtual_network" "pi" {
  name                = "pi-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.pi.location
  resource_group_name = azurerm_resource_group.pi.name
}

resource "azurerm_subnet" "pi" {
  name                 = "pi-subnet"
  resource_group_name  = azurerm_resource_group.pi.name
  virtual_network_name = azurerm_virtual_network.pi.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_network_interface" "pi" {
  name                = "pi-nic"
  location            = azurerm_resource_group.pi.location
  resource_group_name = azurerm_resource_group.pi.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.pi.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pi.id
  }
}

resource "azurerm_public_ip" "pi" {
  name                = "pi-pip"
  location            = azurerm_resource_group.pi.location
  resource_group_name = azurerm_resource_group.pi.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_linux_virtual_machine" "pi" {
  name                = "pi-ubuntu-01"
  resource_group_name = azurerm_resource_group.pi.name
  location            = azurerm_resource_group.pi.location
  size                = "Standard_B1s"  # FREE TIER
  admin_username      = "azureuser"

  network_interface_ids = [azurerm_network_interface.pi.id]

  admin_ssh_key {
    username   = "azureuser"
    public_key = file("~/.ssh/id_rsa_azure.pub")
  }

  os_disk {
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

output "public_ip" {
  value = azurerm_public_ip.pi.ip_address
}

output "ssh" {
  value = "ssh azureuser@${azurerm_public_ip.pi.ip_address}"
}
