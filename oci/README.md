# OCI VPN 伺服器部署指南

這是一份使用 **Oracle Cloud Infrastructure (OCI)** 建立 VPN 跳板機的完整方案。

## 📋 先決條件

### 1. OCI 帳號設定

您需要一個 OCI 帳號（付費或 Free Tier 皆可）：

1. 前往 [cloud.oracle.com](https://cloud.oracle.com) 註冊帳號
2. 完成信用卡驗證（即使使用 Free Tier 也需要）
3. 記下您的 **Compartment OCID**（稍後需要）

### 2. 安裝必要工具

```bash
# Terraform (1.6+)
brew install terraform  # macOS
# 或從 https://www.terraform.io/downloads 下載

# OCI CLI (可選，但建議安裝)
brew install oci-cli  # macOS
```

### 3. SSH 金鑰對

```bash
# 如果還沒有 SSH 金鑰，請產生一組
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa
```

### 4. OCI API Key 設定

這是最重要的步驟，請參閱 [OCI_API_SETUP.md](./OCI_API_SETUP.md) 取得詳細指南。

**快速設定步驟：**

1. 登入 OCI Console
2. 點擊右上角使用者圖示 → **My Profile**
3. 左側選單 → **API Keys** → **Add API Key**
4. 選擇 **Generate API Key Pair** → 下載私鑰 (`.pem` 檔案)
5. 點擊 **Add**，複製顯示的設定內容
6. 建立設定檔：

```bash
mkdir -p ~/.oci
nano ~/.oci/config
```

貼上複製的內容，並修改 `key_file` 路徑：

```ini
[DEFAULT]
user=ocid1.user.oc1..aaaaaa...
fingerprint=xx:xx:xx:xx:...
key_file=~/.oci/oci_api_key.pem  # 修改為您下載的私鑰路徑
tenancy=ocid1.tenancy.oc1..aaaaaa...
region=ap-tokyo-1
```

7. 設定私鑰權限：

```bash
chmod 600 ~/.oci/oci_api_key.pem
chmod 600 ~/.oci/config
```

---

## 🚀 快速部署

### 步驟 1：準備設定檔

```bash
# 進入 OCI 目錄
cd oci

# 複製範例設定檔
cp terraform.tfvars.example terraform.tfvars

# 編輯設定檔，填入您的 Compartment OCID
nano terraform.tfvars
```

**最小設定（必填）：**

```hcl
# 您的 Compartment OCID（必填）
compartment_ocid = "ocid1.compartment.oc1..aaaaaa..."

# 選擇部署區域（可選，預設為東京）
region = "ap-tokyo-1"
```

### 步驟 2：初始化 Terraform

```bash
terraform init
```

### 步驟 3：檢查部署計劃

```bash
terraform plan
```

### 步驟 4：執行部署

```bash
terraform apply
```

輸入 `yes` 確認後，Terraform 會自動：

1. ✅ 建立 VCN（虛擬雲端網路）
2. ✅ 設定子網路與安全規則
3. ✅ 啟動 ARM 運算實例
4. ✅ 安裝並設定 OpenVPN
5. ✅ 產生客戶端配置檔

**部署時間：約 5-10 分鐘**

### 步驟 5：取得 VPN 配置檔

部署完成後，Terraform 會顯示 VPN 配置檔內容。您也可以使用以下指令取得：

```bash
# 方法 1：使用 Terraform output
terraform output vpn_client_config_retrieval

# 方法 2：直接 SSH 取得
ssh -i ~/.ssh/id_rsa ubuntu@<SERVER_IP> 'sudo cat /root/client.ovpn' > client.ovpn
```

---

## 🌍 區域選擇指南

OCI 支援多個區域，選擇離您最近的區域可獲得最佳延遲：

### 推薦區域

| 區域代碼 | 位置 | 適用地區 | 延遲（參考） |
|---------|------|---------|------------|
| `ap-tokyo-1` | 日本東京 | 亞洲、台灣 | ~40ms |
| `ap-osaka-1` | 日本大阪 | 亞洲（東京備選） | ~45ms |
| `ap-seoul-1` | 韓國首爾 | 亞洲 | ~50ms |
| `eu-madrid-1` | 西班牙馬德里 | 歐洲 | ~200ms |
| `us-sanjose-1` | 美國聖荷西 | 美洲 | ~150ms |

### 如何更換區域

**方法 1：修改 terraform.tfvars**

```hcl
region = "eu-madrid-1"  # 改為馬德里
```

**方法 2：使用命令列參數**

```bash
terraform apply -var="region=eu-madrid-1"
```

**⚠️ 重要提醒：**

在更換區域前，請先在 OCI Console 中「訂閱」該區域：

1. 登入 OCI Console
2. 點擊頂部的 **Region** 選單
3. 選擇 **Manage Regions**
4. 找到目標區域，點擊 **Subscribe**
5. 等待幾分鐘生效

---

## 💰 成本分析

### 預設配置（1 OCPU + 1GB RAM）

| 項目 | 規格 | 單價 | 每月費用 (USD) |
|-----|------|------|---------------|
| **運算 (CPU)** | 1 OCPU (ARM) | $0.01/小時 | $7.20 |
| **記憶體 (RAM)** | 1 GB | $0.0015/小時 | $1.08 |
| **儲存 (Disk)** | 50 GB | $0.0255/GB/月 | $1.28 |
| **公網 IP** | 1 個 | 免費 | $0.00 |
| **網路流量** | 10 TB/月 | 免費 | $0.00 |
| **總計** | | | **$9.56** |

### 成本優化建議

#### 💡 省錢方案 1：降低記憶體

OpenVPN 實際只需要約 200-300MB RAM，1GB 已經非常充裕。如果您想進一步省錢：

```hcl
# 不建議低於 1GB，但技術上可行
instance_memory_in_gbs = 1  # 保持預設即可
```

#### 💡 省錢方案 2：關機不用時

OCI 支援關機（Stop），關機時：
- ✅ **不收取** CPU 和 RAM 費用
- ❌ **仍收取** 儲存費用（約 $1.28/月）

```bash
# 關機（停止計費 CPU/RAM）
oci compute instance action --action STOP --instance-id <INSTANCE_OCID>

# 開機
oci compute instance action --action START --instance-id <INSTANCE_OCID>
```

#### 💡 省錢方案 3：使用 Free Tier

OCI 提供永久免費的 ARM 資源（需符合條件）：
- 4 OCPU + 24GB RAM（可分配給多個實例）
- 200GB 儲存空間
- 10TB 出站流量

如果您的帳號符合 Free Tier 資格，本方案可以**完全免費**運行！

### 與 Azure 成本對比

| 方案 | 每月費用 | 免費流量 | 超額流量費 |
|-----|---------|---------|-----------|
| **Azure B1ls** | $8.30 | 100GB | $0.087/GB |
| **OCI ARM** | $9.56 | **10TB** | $0.0085/GB |

**結論：** 即使每月多花 $1.26，OCI 提供的流量是 Azure 的 **100 倍**！

---

## 🔧 進階設定

### 自訂 VPN 客戶端名稱

```hcl
# terraform.tfvars
vpn_client_name = "my-macbook"
```

### 更改 OpenVPN 埠號

```hcl
# terraform.tfvars
openvpn_port = 443  # 使用 HTTPS 埠，避免某些網路封鎖
```

### 自訂 DNS 提供商

預設使用 **Google DNS (8.8.8.8)**，您可以根據需求更換：

```hcl
# terraform.tfvars
dns_provider = 4  # Google DNS (預設，推薦)
```

**可用選項：**

| 選項 | DNS 提供商 | DNS 伺服器 | 特色 |
|-----|-----------|-----------|------|
| `1` | 系統預設 | 依系統設定 | 使用系統 DNS |
| `2` | 自訂 DNS | 自行設定 | 需手動配置 |
| `3` | Cloudflare | 1.1.1.1 | 速度快、隱私保護 |
| `4` | Google | 8.8.8.8 | **穩定可靠（預設）** |
| `5` | Quad9 | 9.9.9.9 | 安全防護 |
| `6` | OpenDNS | 208.67.222.222 | 內容過濾 |

**推薦選擇：**
- 🟢 **一般使用**：選項 4 (Google DNS) - 穩定可靠
- 🔵 **注重隱私**：選項 3 (Cloudflare) - 速度快且隱私保護好
- 🟡 **家長控制**：選項 6 (OpenDNS) - 可過濾不當內容
- 🟠 **安全防護**：選項 5 (Quad9) - 惡意網站攔截

### 增加運算資源

```hcl
# terraform.tfvars
instance_ocpus         = 2  # 增加到 2 核心
instance_memory_in_gbs = 4  # 增加到 4GB RAM
```

**成本影響：**
- 2 OCPU: $14.40/月（+$7.20）
- 4GB RAM: $4.32/月（+$3.24）

### 新增多個 VPN 客戶端

部署完成後，SSH 進入伺服器：

```bash
ssh -i ~/.ssh/id_rsa ubuntu@<SERVER_IP>
sudo bash openvpn-install.sh
```

選擇「新增客戶端」選項，輸入名稱（例如：`my-iphone`），腳本會產生新的 `.ovpn` 檔案。

---

## 🔍 故障排除

### 問題 1：Out of Capacity（資源不足）

**症狀：** Terraform 報錯 `Out of host capacity`

**原因：** ARM 實例在某些區域可能暫時缺貨（即使是付費帳號）

**解決方案：**

1. **更換區域**：嘗試其他區域（例如從東京換到大阪）
   ```bash
   terraform apply -var="region=ap-osaka-1"
   ```

2. **更換可用區域**：修改 `main.tf` 中的 `availability_domain`
   ```hcl
   availability_domain = data.oci_identity_availability_domains.ads.availability_domains[1].name
   ```

3. **使用 AMD 架構**（較貴）：
   ```hcl
   # 修改 main.tf
   shape = "VM.Standard.E4.Flex"  # AMD 架構
   ```

4. **等待並重試**：ARM 資源通常會在幾小時內補貨

### 問題 2：SSH 連線失敗

**症狀：** `remote-exec` provisioner 連線超時

**解決方案：**

1. **檢查 SSH 金鑰權限**：
   ```bash
   chmod 600 ~/.ssh/id_rsa
   chmod 644 ~/.ssh/id_rsa.pub
   ```

2. **手動測試 SSH**：
   ```bash
   ssh -i ~/.ssh/id_rsa ubuntu@<SERVER_IP>
   ```

3. **檢查安全規則**：確認 Security List 允許您的 IP 連線到 port 22

4. **增加超時時間**：
   ```hcl
   # variables.tf
   ssh_connection_timeout = "15m"  # 增加到 15 分鐘
   ```

### 問題 3：OpenVPN 安裝失敗

**症狀：** 安裝腳本執行錯誤

**解決方案：**

1. **手動安裝**：
   ```bash
   ssh -i ~/.ssh/id_rsa ubuntu@<SERVER_IP>
   curl -O https://raw.githubusercontent.com/angristan/openvpn-install/master/openvpn-install.sh
   chmod +x openvpn-install.sh
   sudo bash openvpn-install.sh
   ```

2. **檢查系統日誌**：
   ```bash
   sudo journalctl -xe
   sudo cat /var/log/cloud-init-output.log
   ```

### 問題 4：VPN 連線成功但無法上網

**症狀：** VPN 已連線，但無法存取網際網路

**解決方案：**

1. **檢查 IP 轉發**：
   ```bash
   ssh -i ~/.ssh/id_rsa ubuntu@<SERVER_IP>
   sudo sysctl net.ipv4.ip_forward
   # 應該顯示 net.ipv4.ip_forward = 1
   ```

2. **檢查 iptables 規則**：
   ```bash
   sudo iptables -t nat -L POSTROUTING -v
   ```

3. **重啟 OpenVPN 服務**：
   ```bash
   sudo systemctl restart openvpn@server
   ```

### 問題 5：無法取得 Compartment OCID

**解決方案：**

1. 登入 OCI Console
2. 點擊左上角選單 → **Identity & Security** → **Compartments**
3. 找到您要使用的 Compartment（通常是 root 或您建立的）
4. 點擊 Compartment 名稱
5. 複製 **OCID** 欄位的值

---

## 📱 客戶端設定

### macOS

1. 安裝 [Tunnelblick](https://tunnelblick.net/) 或 [OpenVPN Connect](https://openvpn.net/client/)
2. 雙擊 `.ovpn` 檔案匯入
3. 點擊「連線」

### Windows

1. 安裝 [OpenVPN GUI](https://openvpn.net/community-downloads/)
2. 將 `.ovpn` 檔案放到 `C:\Program Files\OpenVPN\config\`
3. 右鍵點擊系統匣的 OpenVPN 圖示 → 連線

### iOS / Android

1. 安裝 **OpenVPN Connect** App
2. 透過 AirDrop / Email 傳送 `.ovpn` 檔案到手機
3. 開啟檔案，選擇「匯入到 OpenVPN」
4. 點擊連線

---

## 🛡️ 安全建議

### 1. 限制 SSH 存取

修改 Security List，只允許您的 IP 連線：

```hcl
# main.tf 中的 SSH 規則
ingress_security_rules {
  protocol = "6"
  source   = "YOUR_IP_ADDRESS/32"  # 改為您的 IP
  # ...
}
```

### 2. 定期更新系統

```bash
ssh -i ~/.ssh/id_rsa ubuntu@<SERVER_IP>
sudo apt update && sudo apt upgrade -y
```

### 3. 啟用 OCI 監控

```hcl
# variables.tf
enable_monitoring = true  # 預設已啟用
```

### 4. 備份 VPN 配置

```bash
# 定期備份所有客戶端配置
ssh -i ~/.ssh/id_rsa ubuntu@<SERVER_IP> 'sudo tar -czf /tmp/vpn-backup.tar.gz /root/*.ovpn /etc/openvpn'
scp -i ~/.ssh/id_rsa ubuntu@<SERVER_IP>:/tmp/vpn-backup.tar.gz ./vpn-backup-$(date +%Y%m%d).tar.gz
```

---

## 🗑️ 清除資源

當您不再需要 VPN 伺服器時：

```bash
terraform destroy
```

這會刪除所有建立的資源，停止計費。

**⚠️ 注意：** 此操作無法復原，請確保已備份重要資料。

---

## 📚 相關文件

- [OCI API 設定指南](./OCI_API_SETUP.md)
- [故障排除完整指南](./TROUBLESHOOTING.md)
- [變數參考文件](./variables.tf)
- [Terraform 官方文件](https://registry.terraform.io/providers/oracle/oci/latest/docs)

---

## 🤝 支援與貢獻

如有問題或建議，歡迎提交 Issue 或 Pull Request。

---

## 📄 授權

本專案使用 MIT 授權，可自由使用、修改和分發。