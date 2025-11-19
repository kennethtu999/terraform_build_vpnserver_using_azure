# main.tf (Enhanced Version: Spain, B1ls, Auto-install OpenVPN with Auto-Scheduling)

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

variable "enable_auto_schedule" {
  description = "是否啟用 VM 自動排程 (每天早上 1 點關閉, 9 點啟動)"
  type        = bool
  default     = true
}

variable "timezone" {
  description = "排程使用的時區"
  type        = string
  default     = "Asia/Taipei"
}

variable "vm_start_time_utc" {
  description = "VM 啟動時間 (UTC) - 台北時區 09:00 = UTC 01:00"
  type        = string
  default     = "01:00"
}

variable "vm_stop_time_utc" {
  description = "VM 關閉時間 (UTC) - 台北時區 01:00 = UTC 17:00 (前一天)"
  type        = string
  default     = "17:00"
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
      # 等待 cloud-init 完成
      "cloud-init status --wait",
      
      # 等待系統完全就緒
      "echo 'Waiting for system to be ready...'",
      "sleep 30",
      
      # 檢查 OpenVPN 是否已安裝
      "if [ -f /usr/sbin/openvpn ] && [ -f /root/${var.vpn_client_name}.ovpn ]; then",
      "  echo 'OpenVPN is already installed, skipping installation...'",
      "  sudo cat /root/${var.vpn_client_name}.ovpn",
      "else",
      "  echo 'Installing OpenVPN...'",
      "  export AUTO_INSTALL=y",
      "  export CLIENT=${var.vpn_client_name}",
      "  export ENDPOINT=${self.public_ip_address}",
      "  wget https://git.io/vpn -O openvpn-install.sh",
      "  sudo bash openvpn-install.sh",
      "  sudo cat /root/${var.vpn_client_name}.ovpn",
      "fi"
    ]
    connection {
      type        = "ssh"
      user        = var.admin_username
      host        = self.public_ip_address
      private_key = file("~/.ssh/id_rsa")
      timeout     = "10m"
    }
  }
}

# Azure Automation Account for VM scheduling
resource "azurerm_automation_account" "automation" {
  count               = var.enable_auto_schedule ? 1 : 0
  name                = "vpn-automation-spain"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku_name            = "Basic"

  identity {
    type = "SystemAssigned"
  }

  tags = {
    purpose = "VM Auto-scheduling"
  }
}

# Role assignment for Automation Account to manage VM
resource "azurerm_role_assignment" "automation_vm_contributor" {
  count                = var.enable_auto_schedule ? 1 : 0
  scope                = azurerm_linux_virtual_machine.vm.id
  role_definition_name = "Virtual Machine Contributor"
  principal_id         = azurerm_automation_account.automation[0].identity[0].principal_id

  depends_on = [azurerm_automation_account.automation]
}

# Runbook to start VM
resource "azurerm_automation_runbook" "start_vm" {
  count                   = var.enable_auto_schedule ? 1 : 0
  name                    = "Start-VPN-VM"
  location                = azurerm_resource_group.rg.location
  resource_group_name     = azurerm_resource_group.rg.name
  automation_account_name = azurerm_automation_account.automation[0].name
  log_verbose             = true
  log_progress            = true
  runbook_type            = "PowerShell"

  content = <<-CONTENT
    param(
        [string]$ResourceGroupName = "${azurerm_resource_group.rg.name}",
        [string]$VMName = "${azurerm_linux_virtual_machine.vm.name}"
    )

    try {
        Write-Output "Connecting to Azure with Managed Identity..."
        Connect-AzAccount -Identity
        
        Write-Output "Starting VM: $VMName in Resource Group: $ResourceGroupName"
        Start-AzVM -ResourceGroupName $ResourceGroupName -Name $VMName -NoWait
        
        Write-Output "VM start command sent successfully"
    }
    catch {
        Write-Error "Failed to start VM: $_"
        throw
    }
  CONTENT
}

# Runbook to stop VM
resource "azurerm_automation_runbook" "stop_vm" {
  count                   = var.enable_auto_schedule ? 1 : 0
  name                    = "Stop-VPN-VM"
  location                = azurerm_resource_group.rg.location
  resource_group_name     = azurerm_resource_group.rg.name
  automation_account_name = azurerm_automation_account.automation[0].name
  log_verbose             = true
  log_progress            = true
  runbook_type            = "PowerShell"

  content = <<-CONTENT
    param(
        [string]$ResourceGroupName = "${azurerm_resource_group.rg.name}",
        [string]$VMName = "${azurerm_linux_virtual_machine.vm.name}"
    )

    try {
        Write-Output "Connecting to Azure with Managed Identity..."
        Connect-AzAccount -Identity
        
        Write-Output "Stopping (deallocating) VM: $VMName in Resource Group: $ResourceGroupName"
        Stop-AzVM -ResourceGroupName $ResourceGroupName -Name $VMName -Force -NoWait
        
        Write-Output "VM stop command sent successfully"
    }
    catch {
        Write-Error "Failed to stop VM: $_"
        throw
    }
  CONTENT
}

# Schedule to start VM daily at 9 AM Taipei time (1 AM UTC)
resource "azurerm_automation_schedule" "start_vm_schedule" {
  count                   = var.enable_auto_schedule ? 1 : 0
  name                    = "Start-VPN-VM-Daily"
  resource_group_name     = azurerm_resource_group.rg.name
  automation_account_name = azurerm_automation_account.automation[0].name
  frequency               = "Day"
  interval                = 1
  timezone                = "UTC"
  start_time              = formatdate("YYYY-MM-DD'T'${var.vm_start_time_utc}:00Z", timeadd(timestamp(), "24h"))
  description             = "Start VPN VM daily at 9 AM Taipei time (1 AM UTC)"
}

# Schedule to stop VM daily at 1 AM Taipei time (5 PM UTC previous day)
resource "azurerm_automation_schedule" "stop_vm_schedule" {
  count                   = var.enable_auto_schedule ? 1 : 0
  name                    = "Stop-VPN-VM-Daily"
  resource_group_name     = azurerm_resource_group.rg.name
  automation_account_name = azurerm_automation_account.automation[0].name
  frequency               = "Day"
  interval                = 1
  timezone                = "UTC"
  start_time              = formatdate("YYYY-MM-DD'T'${var.vm_stop_time_utc}:00Z", timeadd(timestamp(), "24h"))
  description             = "Stop VPN VM daily at 1 AM Taipei time (5 PM UTC previous day)"
}

# Link start schedule to runbook
resource "azurerm_automation_job_schedule" "start_vm_job" {
  count                   = var.enable_auto_schedule ? 1 : 0
  resource_group_name     = azurerm_resource_group.rg.name
  automation_account_name = azurerm_automation_account.automation[0].name
  schedule_name           = azurerm_automation_schedule.start_vm_schedule[0].name
  runbook_name            = azurerm_automation_runbook.start_vm[0].name
}

# Link stop schedule to runbook
resource "azurerm_automation_job_schedule" "stop_vm_job" {
  count                   = var.enable_auto_schedule ? 1 : 0
  resource_group_name     = azurerm_resource_group.rg.name
  automation_account_name = azurerm_automation_account.automation[0].name
  schedule_name           = azurerm_automation_schedule.stop_vm_schedule[0].name
  runbook_name            = azurerm_automation_runbook.stop_vm[0].name
}

output "vpn_server_public_ip" {
  value = azurerm_linux_virtual_machine.vm.public_ip_address
}

output "vpn_client_config_info" {
  value = "The .ovpn client configuration is printed above in the apply log. You can also retrieve it by running 'sudo cat /root/${var.vpn_client_name}.ovpn' on the VM."
}

output "automation_account_info" {
  value = var.enable_auto_schedule ? {
    name = azurerm_automation_account.automation[0].name
    start_schedule = "Daily at 9:00 AM Taipei time (1:00 AM UTC)"
    stop_schedule  = "Daily at 1:00 AM Taipei time (5:00 PM UTC previous day)"
  } : null
  description = "Automation account details for VM scheduling"
}
