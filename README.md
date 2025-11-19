## 自建 Azure VPN 跳板機（含自動開關機）

這是一份「自己養 VPN 跳板機」的 Terraform 方案：利用 Azure Spain Central 的 `Standard_B1ls` 極低成本 VM + Ubuntu 22.04 LTS，自動安裝 OpenVPN，完全不依賴任何雲端 VPN 訂閱服務。你掌控所有設定、金鑰與流量來源，既省錢又保有高安全性。

### 為何選擇自建

- **安全掌控**：私有 VM、自己的 SSH / VPN 金鑰，沒有第三方存取你的流量。
- **成本極低**：`B1ls` 每月僅數美元，再搭配排程自動關機，幾乎是商用 VPN 的零頭。
- **彈性自訂**：所有網路、NSG、OpenVPN 參數都在 `main.tf` 裡，改一行即可重佈署。

### 方案特色

- Terraform 一鍵建立 Resource Group、VNet、Subnet、NSG、Public IP、NIC、VM。
- VM 透過 `remote-exec` 自動下載 `openvpn-install.sh`，開機即生成第一個 `.ovpn`。
- Azure Automation Runbook 於台北時間每日 01:00 關機、09:00 開機，只在需要時付費。
- 系統指派身分自動取得 `Virtual Machine Contributor` 權限，Runbook 不需額外密碼。

### 先決條件

- Terraform 1.6+，`azurerm` provider `~> 3.0`
- 已登入 Azure CLI 或具備 Service Principal
- SSH Key Pair：私鑰 `~/.ssh/id_rsa_azure_vpn`、公鑰 `~/.ssh/id_rsa.pub`

### 主要變數

| 變數 | 預設值 | 說明 |
| --- | --- | --- |
| `resource_group_name` | `vpn-server-rg-spain` | Azure 資源群組名稱 |
| `location` | `SpainCentral` | 伺服器部署區域 |
| `vm_size` | `Standard_B1ls` | VM 規格（512MB RAM） |
| `admin_username` | `azureuser` | VM SSH 使用者 |
| `vpn_client_name` | `my-macbook` | 預設 OpenVPN 客戶端檔名 |
| `vm_schedule_timezone` | `Asia/Taipei` | Runbook 排程時區 |
| `vm_shutdown_time` | `01:00` | 每日關機時間 |
| `vm_startup_time` | `09:00` | 每日開機時間 |
| `local.vm_schedule_start_date` | `2025-01-01` | 排程啟動日期 |

部署前依需求修改 `main.tf` 中的預設值。

### 快速部署

1. `terraform init`
2. `terraform plan -out plan.tfplan`
3. `terraform apply plan.tfplan`

完成後：

- `vpn_server_public_ip` 輸出可立即 SSH / VPN 連線，也能綁定到你的 DNS。
- Terraform 日誌會顯示 `${vpn_client_name}.ovpn`；如需再次取得，SSH 進機器執行 `sudo cat /root/${vpn_client_name}.ovpn`。

### 自動化排程

`main.tf` 會建立兩個 PowerShell 7.2 Runbook：

- `StartVpnVmDaily`：每天 `${vm_startup_time}` 透過系統指派身分 `Start-AzVM`
- `StopVpnVmDaily`：每天 `${vm_shutdown_time}` 執行 `Stop-AzVM -Force`

Runbook 會自動匯入 `Az.Accounts 2.12.0` 與 `Az.Compute 4.33.0` 模組，可依需求調整腳本或排程頻率。

### 清除資源

執行 `terraform destroy` 可一次移除 VM、網路元件、Automation Account、Runbook、Schedule 以及角色指派，確保沒有殘留費用。
