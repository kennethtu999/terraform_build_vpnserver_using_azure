# 自建 VPN 跳板機專案

這是一份完整的「自己養 VPN 跳板機」Terraform 方案，提供 **Azure** 和 **Oracle Cloud (OCI)** 兩種部署選擇。使用 Ubuntu 22.04 LTS + OpenVPN，完全不依賴任何雲端 VPN 訂閱服務。您掌控所有設定、金鑰與流量來源，既省錢又保有高安全性。

---

## 🎯 選擇適合您的方案

本專案提供兩種雲端平台方案，請根據您的需求選擇：

### 方案比較

| 比較項目 | Azure (B1ls) | OCI (ARM) | 推薦場景 |
|---------|-------------|-----------|---------|
| **每月費用** | ~$8.30 | ~$9.56 | 相近 |
| **免費流量** | 100GB | **10TB** | **OCI 勝出 100 倍** |
| **適合使用量** | 輕量使用 | 重度使用 | OCI 適合大流量 |
| **自動排程** | ✅ 支援 | ❌ 需手動 | Azure 更省錢 |
| **設定複雜度** | 簡單 | 中等 | Azure 較易上手 |
| **CPU 架構** | x86 | ARM (更高效) | OCI 效能更好 |
| **超額流量費** | $0.087/GB | $0.0085/GB | OCI 便宜 10 倍 |

### 🔵 選擇 Azure 方案（當前目錄）

**適合您如果：**
- ✅ 每月流量需求 < 100GB
- ✅ 希望自動排程開關機節省成本
- ✅ 已有 Azure 帳號或熟悉 Azure
- ✅ 想要最簡單的設定流程

**特色：**
- 自動排程：每天台北時間 01:00 關機、09:00 開機
- 極低成本：每天運行 8 小時僅需 ~$3.50/月
- 簡單設定：Azure CLI 登入即可開始

**快速開始：** 繼續閱讀下方的 [Azure 部署指南](#azure-部署指南)

### 🟠 選擇 OCI 方案（`oci/` 目錄）

**適合您如果：**
- ✅ 每月流量需求 > 100GB（最高 10TB）
- ✅ 需要 24/7 全天候運行
- ✅ 想要更強的 ARM 處理器效能
- ✅ 願意花 5 分鐘設定 OCI API Key

**特色：**
- 超大流量：每月 10TB 免費流量
- ARM 架構：Ampere A1 處理器，加密效能優異
- 全球部署：支援東京、馬德里、聖荷西等多區域
- 成本透明：計費簡單，無隱藏費用

**快速開始：** 前往 [`oci/` 目錄](./oci/) 查看 [OCI 部署指南](./oci/README.md)

---

## Azure 部署指南

> **注意：** 以下內容為 Azure 方案的部署指南。如果您選擇 OCI 方案，請前往 [`oci/README.md`](./oci/README.md)。

這是 Azure 版本的 VPN 跳板機方案：利用 Azure Spain Central 的 `Standard_B1ls` 極低成本 VM + Ubuntu 22.04 LTS，自動安裝 OpenVPN，完全不依賴任何雲端 VPN 訂閱服務。

### 為何選擇自建

- **安全掌控**：私有 VM、自己的 SSH / VPN 金鑰，沒有第三方存取你的流量。
- **成本極低**：`B1ls` 每月僅數美元，再搭配排程自動關機，幾乎是商用 VPN 的零頭。
- **彈性自訂**：所有網路、NSG、OpenVPN 參數都在 `main.tf` 裡，改一行即可重佈署。
- **智能部署**：自動檢測 OpenVPN 安裝狀態，避免重複安裝，支援冪等性部署。

### 方案特色

- ✅ Terraform 一鍵建立 Resource Group、VNet、Subnet、NSG、Public IP、NIC、VM
- ✅ VM 透過 `remote-exec` 自動下載 `openvpn-install.sh`，開機即生成第一個 `.ovpn`
- ✅ Azure Automation Runbook 於台北時間每日 01:00 關機、09:00 開機，只在需要時付費
- ✅ 系統指派身分（Managed Identity）自動取得 `Virtual Machine Contributor` 權限
- ✅ OpenVPN 安裝狀態檢查，避免重複執行安裝腳本
- ✅ 可選擇性啟用/停用自動排程功能

### 先決條件

- Terraform 1.6+，`azurerm` provider `~> 3.0`
- 已登入 Azure CLI 或具備 Service Principal
- SSH Key Pair：私鑰 `~/.ssh/id_rsa`、公鑰 `~/.ssh/id_rsa.pub`
  - 產生金鑰：`ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa`

### 主要變數

| 變數 | 預設值 | 說明 |
| --- | --- | --- |
| `resource_group_name` | `vpn-server-rg-spain` | Azure 資源群組名稱 |
| `location` | `SpainCentral` | 伺服器部署區域 |
| `vm_size` | `Standard_B1ls` | VM 規格（512MB RAM） |
| `admin_username` | `azureuser` | VM SSH 使用者 |
| `vpn_client_name` | `my-macbook` | 預設 OpenVPN 客戶端檔名 |
| `enable_auto_schedule` | `true` | 是否啟用 VM 自動排程 |
| `timezone` | `Asia/Taipei` | 排程使用的時區 |
| `vm_start_time_utc` | `01:00` | VM 啟動時間（UTC）- 對應台北時區 09:00 |
| `vm_stop_time_utc` | `17:00` | VM 關閉時間（UTC）- 對應台北時區 01:00（次日） |

**時區說明**：
- 台北時區（Asia/Taipei）= UTC+8
- 台北時間 09:00 = UTC 01:00
- 台北時間 01:00 = UTC 17:00（前一天）

部署前依需求修改 `main.tf` 中的預設值。

### 快速部署

1. **初始化 Terraform**
   ```bash
   terraform init
   ```

2. **檢查部署計劃**
   ```bash
   terraform plan -out plan.tfplan
   ```

3. **執行部署**
   ```bash
   terraform apply plan.tfplan
   ```

4. **取得輸出資訊**
   ```bash
   terraform output
   ```

完成後：

- `vpn_server_public_ip` 輸出可立即 SSH / VPN 連線，也能綁定到你的 DNS
- Terraform 日誌會顯示 `${vpn_client_name}.ovpn` 內容
- 如需再次取得配置檔，SSH 進機器執行：
  ```bash
  ssh azureuser@<VM_PUBLIC_IP>
  sudo cat /root/my-macbook.ovpn
  ```

### 自動化排程

當 `enable_auto_schedule = true` 時，`main.tf` 會建立：

#### 1. **Azure Automation Account**
- 名稱：`vpn-automation-spain`
- SKU：Basic（免費 500 分鐘/月）
- 身分驗證：System Assigned Managed Identity

#### 2. **PowerShell Runbooks**

**Start-VPN-VM**（啟動 VM）
```powershell
# 每天台北時間 09:00（UTC 01:00）執行
Connect-AzAccount -Identity
Start-AzVM -ResourceGroupName <rg> -Name <vm> -NoWait
```

**Stop-VPN-VM**（關閉 VM）
```powershell
# 每天台北時間 01:00（UTC 17:00 前一天）執行
Connect-AzAccount -Identity
Stop-AzVM -ResourceGroupName <rg> -Name <vm> -Force -NoWait
```

#### 3. **排程設定**
- **Start-VPN-VM-Daily**：每天 UTC 01:00 執行（台北時間 09:00）
- **Stop-VPN-VM-Daily**：每天 UTC 17:00 執行（台北時間次日 01:00）
- 頻率：每日重複
- 時區：UTC（已轉換台北時區）

#### 4. **權限設定**
- Automation Account 的 Managed Identity 自動獲得 VM 的 `Virtual Machine Contributor` 角色
- 無需手動設定密碼或 Service Principal

### 停用自動排程

如果不需要自動排程功能，可以設定：

```hcl
variable "enable_auto_schedule" {
  default = false
}
```

或在執行 `terraform apply` 時指定：

```bash
terraform apply -var="enable_auto_schedule=false"
```

### 手動控制 VM

即使啟用自動排程，您仍可手動控制 VM：

```bash
# 啟動 VM
az vm start --resource-group vpn-server-rg-spain --name vpn-server-vm-spain

# 關閉 VM（deallocate，停止計費）
az vm deallocate --resource-group vpn-server-rg-spain --name vpn-server-vm-spain

# 查看 VM 狀態
az vm get-instance-view --resource-group vpn-server-rg-spain --name vpn-server-vm-spain --query instanceView.statuses[1]
```

### OpenVPN 安裝機制

部署過程中，`remote-exec` provisioner 會：

1. ✅ 等待 `cloud-init` 完成初始化
2. ✅ 等待 30 秒確保系統完全就緒
3. ✅ 檢查 OpenVPN 是否已安裝（`/usr/sbin/openvpn` 和配置檔）
4. ✅ 如果已安裝，跳過安裝步驟並輸出現有配置
5. ✅ 如果未安裝，執行自動安裝腳本
6. ✅ 輸出生成的 `.ovpn` 客戶端配置檔

這個機制確保：
- **冪等性**：可以安全地重複執行 `terraform apply`
- **穩定性**：增加等待時間和重試邏輯，避免連線失敗
- **效率**：避免重複安裝，節省部署時間

### 連線問題排查

如果 `remote-exec` 連線失敗：

1. **檢查 SSH 金鑰**
   ```bash
   ls -la ~/.ssh/id_rsa ~/.ssh/id_rsa.pub
   chmod 600 ~/.ssh/id_rsa
   chmod 644 ~/.ssh/id_rsa.pub
   ```

2. **手動測試 SSH 連線**
   ```bash
   ssh -i ~/.ssh/id_rsa azureuser@<VM_PUBLIC_IP>
   ```

3. **檢查 NSG 規則**
   - 確保 NSG 允許您的 IP 連線到 port 22
   - 可以在 Azure Portal 中暫時開放 `*` 來源進行測試

4. **查看 VM 開機診斷**
   ```bash
   az vm boot-diagnostics get-boot-log --resource-group vpn-server-rg-spain --name vpn-server-vm-spain
   ```

5. **增加 SSH 連線超時時間**
   - 已設定為 10 分鐘，通常足夠
   - 如需調整，修改 `connection.timeout` 參數

### 成本估算

以 Spain Central 區域為例：

| 項目 | 規格 | 每月成本（USD） |
| --- | --- | --- |
| VM (B1ls) | 512MB RAM, 1 vCPU | ~$3.80 |
| 公共 IP (Standard) | 靜態 IP | ~$3.00 |
| 儲存空間 (Standard LRS) | 30GB OS Disk | ~$1.50 |
| 網路流量 | 前 5GB 免費 | ~$0.00 |
| Automation Account | Basic（500 分鐘/月） | $0.00 |
| **總計（全天運行）** | | **~$8.30** |
| **總計（每天 8 小時）** | | **~$3.50** |

💡 **省錢技巧**：
- 使用自動排程，只在需要時運行 VM
- 非使用時段 VM 會 deallocate，不計算 VM 費用
- 公共 IP 和儲存空間仍會計費，但金額很小

### 監控與維護

#### 查看 Automation Job 執行歷史

```bash
# 列出所有 Job
az automation job list --resource-group vpn-server-rg-spain --automation-account-name vpn-automation-spain

# 查看特定 Job 的輸出
az automation job show --resource-group vpn-server-rg-spain --automation-account-name vpn-automation-spain --name <job-id>
```

#### 手動執行 Runbook

```bash
# 啟動 VM
az automation runbook start --resource-group vpn-server-rg-spain --automation-account-name vpn-automation-spain --name Start-VPN-VM

# 關閉 VM
az automation runbook start --resource-group vpn-server-rg-spain --automation-account-name vpn-automation-spain --name Stop-VPN-VM
```

#### 修改排程時間

如需調整排程時間，修改 `main.tf` 中的變數：

```hcl
variable "vm_start_time_utc" {
  default = "02:00"  # 台北時間 10:00
}

variable "vm_stop_time_utc" {
  default = "18:00"  # 台北時間次日 02:00
}
```

然後執行：
```bash
terraform apply
```

### 清除資源

執行以下命令可一次移除所有資源：

```bash
terraform destroy
```

這會刪除：
- ✅ Virtual Machine
- ✅ Network Interface
- ✅ Public IP Address
- ✅ Network Security Group
- ✅ Virtual Network & Subnet
- ✅ Automation Account
- ✅ Runbooks & Schedules
- ✅ Role Assignments
- ✅ Resource Group

確保沒有殘留費用。

### 常見問題

**Q: 為什麼選擇 Spain Central？**
A: Spain Central 是歐洲較新的區域，B1ls 價格相對便宜，且網路延遲適中。

**Q: 可以改用其他區域嗎？**
A: 可以，修改 `location` 變數即可。建議選擇支援 B1ls 的區域。

**Q: OpenVPN 安裝失敗怎麼辦？**
A: 可以 SSH 進 VM 手動執行安裝腳本，或查看 `/var/log/cloud-init-output.log` 日誌。

**Q: 如何新增更多 VPN 客戶端？**
A: SSH 進 VM，執行 `sudo bash openvpn-install.sh`，選擇新增客戶端選項。

**Q: Automation Account 會產生費用嗎？**
A: Basic 方案每月免費 500 分鐘，每天兩次排程遠低於此限制，不會產生額外費用。

**Q: 如何確認排程是否正常運作？**
A: 在 Azure Portal 的 Automation Account 中查看 Jobs 執行歷史，或使用 Azure CLI 查詢。

### 安全建議

1. **限制 SSH 存取**
   - 修改 NSG 規則，只允許特定 IP 連線
   - 考慮使用 Azure Bastion 作為跳板

2. **定期更新系統**
   ```bash
   ssh azureuser@<VM_IP>
   sudo apt update && sudo apt upgrade -y
   ```

3. **備份 VPN 配置**
   - 定期備份 `/root/*.ovpn` 檔案
   - 保存在安全的位置

4. **監控異常流量**
   - 啟用 Azure Network Watcher
   - 設定流量警報

### 進階自訂

#### 修改 OpenVPN 設定

SSH 進 VM 後，編輯 `/etc/openvpn/server.conf`：

```bash
sudo nano /etc/openvpn/server.conf
sudo systemctl restart openvpn@server
```

#### 新增防火牆規則

修改 `main.tf` 中的 NSG 規則，例如開放 HTTPS：

```hcl
security_rule {
  name                       = "AllowHTTPS"
  priority                   = 1003
  direction                  = "Inbound"
  access                     = "Allow"
  protocol                   = "Tcp"
  source_port_range          = "*"
  destination_port_range     = "443"
  source_address_prefix      = "*"
  destination_address_prefix = "*"
}
```

### 授權

本專案使用 MIT 授權，可自由使用、修改和分發。

### 支援

如有問題或建議，歡迎提交 Issue 或 Pull Request。
