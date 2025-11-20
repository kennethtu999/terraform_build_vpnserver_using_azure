# OCI VPN Server - Variables Configuration
# 此檔案定義所有可配置的變數，使用者可以透過修改預設值或使用 -var 參數來自訂部署

# ============================================================
# 核心身分驗證變數
# ============================================================

variable "compartment_ocid" {
  description = "您的 OCI Compartment ID（必填）- 請從 Oracle Cloud Console 複製"
  type        = string
  # 注意：此變數沒有預設值，必須在部署時提供
  # 可透過 terraform.tfvars 或環境變數 TF_VAR_compartment_ocid 設定
}

# ============================================================
# 區域選擇變數
# ============================================================

variable "region" {
  description = "OCI 部署區域 - 支援的區域包括：ap-tokyo-1（東京）、eu-madrid-1（馬德里）、us-sanjose-1（聖荷西）、ap-seoul-1（首爾）、ap-osaka-1（大阪）"
  type        = string
  default     = "ap-tokyo-1"
  
  validation {
    condition = contains([
      "ap-tokyo-1",      # 日本東京
      "ap-osaka-1",      # 日本大阪
      "ap-seoul-1",      # 韓國首爾
      "eu-madrid-1",     # 西班牙馬德里
      "us-sanjose-1",    # 美國聖荷西
      "us-ashburn-1",    # 美國阿什本
      "eu-frankfurt-1",  # 德國法蘭克福
      "uk-london-1",     # 英國倫敦
      "ap-singapore-1",  # 新加坡
      "ap-sydney-1"      # 澳洲雪梨
    ], var.region)
    error_message = "請選擇有效的 OCI 區域代碼。推薦區域：ap-tokyo-1（東京）、eu-madrid-1（馬德里）、us-sanjose-1（聖荷西）"
  }
}

# ============================================================
# SSH 金鑰設定
# ============================================================

variable "ssh_public_key_path" {
  description = "SSH 公鑰檔案路徑 - 用於 VM 登入驗證"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "ssh_private_key_path" {
  description = "SSH 私鑰檔案路徑 - Terraform 使用此金鑰連線到 VM 進行自動化安裝"
  type        = string
  default     = "~/.ssh/id_rsa"
}

# ============================================================
# 運算資源規格（付費方案優化）
# ============================================================

variable "instance_ocpus" {
  description = "CPU 核心數（OCPU）- 1 OCPU 對 OpenVPN 已足夠"
  type        = number
  default     = 1
  
  validation {
    condition     = var.instance_ocpus >= 1 && var.instance_ocpus <= 4
    error_message = "OCPU 數量必須在 1-4 之間。建議使用 1 以節省成本。"
  }
}

variable "instance_memory_in_gbs" {
  description = "記憶體大小（GB）- 1GB 對 OpenVPN 已足夠"
  type        = number
  default     = 1
  
  validation {
    condition     = var.instance_memory_in_gbs >= 1 && var.instance_memory_in_gbs <= 24
    error_message = "記憶體必須在 1-24 GB 之間。建議使用 1GB 以節省成本。"
  }
}

variable "boot_volume_size_in_gbs" {
  description = "開機磁碟大小（GB）- 50GB 足夠使用"
  type        = number
  default     = 50
  
  validation {
    condition     = var.boot_volume_size_in_gbs >= 50 && var.boot_volume_size_in_gbs <= 200
    error_message = "開機磁碟大小必須在 50-200 GB 之間。"
  }
}

# ============================================================
# 網路設定
# ============================================================

variable "vcn_cidr_block" {
  description = "VCN（虛擬雲端網路）的 CIDR 區塊"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "子網路的 CIDR 區塊"
  type        = string
  default     = "10.0.1.0/24"
}

# ============================================================
# VPN 設定
# ============================================================

variable "vpn_client_name" {
  description = "預設 VPN 客戶端配置檔名稱（例如：my-macbook、my-iphone）"
  type        = string
  default     = "client"
  
  validation {
    condition     = can(regex("^[a-zA-Z0-9-]+$", var.vpn_client_name))
    error_message = "客戶端名稱只能包含英文字母、數字和連字號。"
  }
}

variable "openvpn_port" {
  description = "OpenVPN 服務監聽的 UDP 埠號"
  type        = number
  default     = 1194
  
  validation {
    condition     = var.openvpn_port >= 1024 && var.openvpn_port <= 65535
    error_message = "埠號必須在 1024-65535 之間。"
  }
}

variable "dns_provider" {
  description = "OpenVPN DNS 提供商選擇"
  type        = number
  default     = 4
  
  validation {
    condition     = var.dns_provider >= 1 && var.dns_provider <= 6
    error_message = "DNS 提供商必須在 1-6 之間。1=系統預設, 2=自訂, 3=Cloudflare(1.1.1.1), 4=Google(8.8.8.8), 5=Quad9(9.9.9.9), 6=OpenDNS"
  }
}

# ============================================================
# 資源命名
# ============================================================

variable "resource_name_prefix" {
  description = "資源名稱前綴 - 用於識別此專案的所有資源"
  type        = string
  default     = "vpn"
  
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.resource_name_prefix))
    error_message = "資源名稱前綴必須以小寫字母開頭，只能包含小寫字母、數字和連字號。"
  }
}

# ============================================================
# 標籤設定
# ============================================================

variable "freeform_tags" {
  description = "自由格式標籤 - 用於資源管理和成本追蹤"
  type        = map(string)
  default = {
    Project     = "VPN-Server"
    ManagedBy   = "Terraform"
    Environment = "Production"
  }
}

# ============================================================
# 進階設定
# ============================================================

variable "enable_monitoring" {
  description = "是否啟用 OCI 監控（免費層級）"
  type        = bool
  default     = true
}

variable "ssh_connection_timeout" {
  description = "SSH 連線超時時間（用於 remote-exec provisioner）"
  type        = string
  default     = "10m"
}