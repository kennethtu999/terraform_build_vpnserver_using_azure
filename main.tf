# main.tf (Final Version: Spain, B1ls, Auto-install OpenVPN)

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

variable "resource_group_name" {
  description = "資源群組的名稱"
  type        = string
  default     = "vpn-server-rg-spain"
}

variable "location" {
  description = "Azure 資源所在的區域"
  type        = string
  default     = "SpainCentral" # 建立在西班牙
}

variable "vm_size" {
  description = "VM 的大小"
  type        = string
  default     = "Standard_B1ls" # 512MB RAM, 更便宜
}

variable "admin_username" {
  description = "VM 的管理員使用者名稱"
  type        = string
  default     = "azureuser"
}

variable "vpn_client_name" {
  description = "要產生的第一個 VPN 用戶端設定檔名稱"
  type        = string
  default     = "my-macbook"
}

resource "azurerm_resource_group" "rg" {
  name     = var.resource_group_name
  location = var.location
}

resource "azurerm_public_ip" "pip" {
  name                = "vpn-public-ip-spain"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_virtual_network" "vnet" {
  name                = "vpn-vnet-spain"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
}

resource "azurerm_subnet" "subnet" {
  name                 = "vpn-subnet-spain"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_network_security_group" "nsg" {
  name                = "vpn-nsg-spain"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "AllowSSH"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
  security_rule {
    name                       = "AllowOpenVPN"
    priority                   = 1002
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Udp"
    source_port_range          = "*"
    destination_port_range     = "1194"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_interface" "nic" {
  name                = "vpn-nic-spain"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pip.id
  }
}

resource "azurerm_network_interface_security_group_association" "nsg_assoc" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

resource "azurerm_linux_virtual_machine" "vm" {
  name                  = "vpn-server-vm-spain"
  resource_group_name   = azurerm_resource_group.rg.name
  location              = azurerm_resource_group.rg.location
  size                  = var.vm_size
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.nic.id]

  admin_ssh_key {
    username   = var.admin_username
    public_key = file("~/.ssh/id_rsa.pub")
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }
  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  provisioner "remote-exec" {
    inline = [
      "cloud-init status --wait",
      "export AUTO_INSTALL=y",
      "export CLIENT=${var.vpn_client_name}",
      "export ENDPOINT=${self.public_ip_address}",
      "wget https://git.io/vpn -O openvpn-install.sh",
      "sudo bash openvpn-install.sh",
      "sudo cat /root/${var.vpn_client_name}.ovpn"
    ]
    connection {
      type        = "ssh"
      user        = var.admin_username
      host        = self.public_ip_address
      private_key = file("~/.ssh/id_rsa_azure_vpn")
    }
  }
}

output "vpn_server_public_ip" {
  value = azurerm_linux_virtual_machine.vm.public_ip_address
}

output "vpn_client_config_info" {
  value = "The .ovpn client configuration is printed above in the apply log. You can also retrieve it by running 'sudo cat /root/${var.vpn_client_name}.ovpn' on the VM."
}
