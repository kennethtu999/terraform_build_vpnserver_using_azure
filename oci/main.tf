# OCI VPN Server - Main Configuration
# 此檔案定義 Oracle Cloud Infrastructure 上的 VPN 伺服器完整架構
# 包含：VCN、子網路、安全規則、運算實例、OpenVPN 自動安裝

# ============================================================
# Terraform 與 Provider 設定
# ============================================================

terraform {
  required_version = ">= 1.5.0"
  
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 5.0.0"
    }
    null = {
      source  = "hashicorp/null"
      version = ">= 3.0.0"
    }
  }
}

provider "oci" {
  region = var.region
  # 身分驗證透過以下方式之一：
  # 1. ~/.oci/config 檔案（推薦）
  # 2. 環境變數：TF_VAR_tenancy_ocid, TF_VAR_user_ocid, TF_VAR_fingerprint, TF_VAR_private_key_path
  # 3. Instance Principal（在 OCI 運算實例上執行時）
}

# ============================================================
# 資料來源：取得可用區域資訊
# ============================================================

data "oci_identity_availability_domains" "ads" {
  compartment_id = var.compartment_ocid
}

# 資料來源：搜尋最新的 Ubuntu 22.04 ARM 映像檔
data "oci_core_images" "ubuntu_arm" {
  compartment_id           = var.compartment_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "22.04"
  shape                    = "VM.Standard.A1.Flex"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

# ============================================================
# 網路基礎設施：VCN（虛擬雲端網路）
# ============================================================

resource "oci_core_vcn" "vpn_vcn" {
  compartment_id = var.compartment_ocid
  cidr_block     = var.vcn_cidr_block
  display_name   = "${var.resource_name_prefix}-vcn"
  dns_label      = "${var.resource_name_prefix}vcn"
  
  freeform_tags = var.freeform_tags
}

# 網際網路閘道：允許 VCN 存取公網
resource "oci_core_internet_gateway" "vpn_ig" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vpn_vcn.id
  display_name   = "${var.resource_name_prefix}-internet-gateway"
  enabled        = true
  
  freeform_tags = var.freeform_tags
}

# 路由表：將流量導向網際網路閘道
resource "oci_core_route_table" "vpn_rt" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vpn_vcn.id
  display_name   = "${var.resource_name_prefix}-route-table"
  
  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.vpn_ig.id
  }
  
  freeform_tags = var.freeform_tags
}

# ============================================================
# 安全規則：Security List（防火牆規則）
# ============================================================

resource "oci_core_security_list" "vpn_sl" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vpn_vcn.id
  display_name   = "${var.resource_name_prefix}-security-list"
  
  # 出站規則：允許所有流量（VPN 需要）
  egress_security_rules {
    destination      = "0.0.0.0/0"
    destination_type = "CIDR_BLOCK"
    protocol         = "all"
    stateless        = false
  }
  
  # 入站規則 1：SSH (TCP 22) - 用於管理
  ingress_security_rules {
    protocol    = "6" # TCP
    source      = "0.0.0.0/0"
    source_type = "CIDR_BLOCK"
    stateless   = false
    
    tcp_options {
      min = 22
      max = 22
    }
    
    description = "Allow SSH access for server management"
  }
  
  # 入站規則 2：OpenVPN (UDP 1194) - VPN 連線
  ingress_security_rules {
    protocol    = "17" # UDP
    source      = "0.0.0.0/0"
    source_type = "CIDR_BLOCK"
    stateless   = false
    
    udp_options {
      min = var.openvpn_port
      max = var.openvpn_port
    }
    
    description = "Allow OpenVPN connections"
  }
  
  # 入站規則 3：ICMP (Ping) - 用於網路診斷
  ingress_security_rules {
    protocol    = "1" # ICMP
    source      = "0.0.0.0/0"
    source_type = "CIDR_BLOCK"
    stateless   = false
    
    icmp_options {
      type = 8 # Echo Request
      code = 0
    }
    
    description = "Allow ping for network diagnostics"
  }
  
  freeform_tags = var.freeform_tags
}

# ============================================================
# 子網路：公開子網路（具有公網 IP）
# ============================================================

resource "oci_core_subnet" "vpn_subnet" {
  compartment_id             = var.compartment_ocid
  vcn_id                     = oci_core_vcn.vpn_vcn.id
  cidr_block                 = var.subnet_cidr_block
  display_name               = "${var.resource_name_prefix}-subnet"
  dns_label                  = "${var.resource_name_prefix}subnet"
  route_table_id             = oci_core_route_table.vpn_rt.id
  security_list_ids          = [oci_core_security_list.vpn_sl.id]
  prohibit_public_ip_on_vnic = false # 允許公網 IP
  
  freeform_tags = var.freeform_tags
}

# ============================================================
# 運算實例：ARM 架構 VPN 伺服器
# ============================================================

resource "oci_core_instance" "vpn_server" {
  # 基本設定
  compartment_id      = var.compartment_ocid
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  display_name        = "${var.resource_name_prefix}-server"
  shape               = "VM.Standard.A1.Flex"
  
  # ARM 架構彈性規格
  shape_config {
    ocpus         = var.instance_ocpus
    memory_in_gbs = var.instance_memory_in_gbs
  }
  
  # 網路設定
  create_vnic_details {
    subnet_id        = oci_core_subnet.vpn_subnet.id
    assign_public_ip = true
    display_name     = "${var.resource_name_prefix}-vnic"
    hostname_label   = "${var.resource_name_prefix}server"
  }
  
  # 作業系統映像檔與開機磁碟
  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_arm.images[0].id
    boot_volume_size_in_gbs = var.boot_volume_size_in_gbs
  }
  
  # SSH 金鑰設定
  metadata = {
    ssh_authorized_keys = file(var.ssh_public_key_path)
    user_data = base64encode(templatefile("${path.module}/cloud-init.yaml", {
      vpn_client_name = var.vpn_client_name
      openvpn_port    = var.openvpn_port
    }))
  }
  
  # 標籤
  freeform_tags = var.freeform_tags
  
  # 生命週期設定
  lifecycle {
    ignore_changes = [
      source_details[0].source_id, # 忽略映像檔更新
    ]
  }
  
  # 等待實例完全啟動
  timeouts {
    create = "30m"
  }
}

# ============================================================
# 自動化安裝：OpenVPN 設定與客戶端配置產生
# ============================================================

resource "null_resource" "install_openvpn" {
  # 當實例 IP 變更時重新執行
  triggers = {
    instance_id = oci_core_instance.vpn_server.id
    public_ip   = oci_core_instance.vpn_server.public_ip
  }
  
  # SSH 連線設定
  connection {
    type        = "ssh"
    user        = "ubuntu"
    host        = oci_core_instance.vpn_server.public_ip
    private_key = file(var.ssh_private_key_path)
    timeout     = var.ssh_connection_timeout
  }
  
  # 遠端執行安裝腳本
  provisioner "remote-exec" {
    inline = [
      # 設定非互動模式
      "export DEBIAN_FRONTEND=noninteractive",
      
      # 等待 cloud-init 完成（最多等待 5 分鐘）
      "echo '⏳ 等待系統初始化完成...'",
      "timeout 300 bash -c 'until [ -f /var/lib/cloud/instance/boot-finished ]; do echo \"等待 cloud-init...\"; sleep 5; done' || echo '⚠️  cloud-init 超時，繼續執行'",
      
      # 額外等待確保系統穩定
      "echo '⏳ 等待系統穩定...'",
      "sleep 30",
      
      # 檢查是否已安裝 OpenVPN
      "if [ -f /usr/sbin/openvpn ] && [ -f /root/${var.vpn_client_name}.ovpn ]; then",
      "  echo '✅ OpenVPN 已安裝，跳過安裝步驟'",
      "  echo '📄 顯示現有客戶端配置：'",
      "  sudo cat /root/${var.vpn_client_name}.ovpn",
      "else",
      "  echo '📦 開始安裝 OpenVPN...'",
      "  ",
      "  # 更新套件清單",
      "  sudo apt-get update -qq",
      "  ",
      "  # 下載 OpenVPN 安裝腳本",
      "  curl -fsSL https://raw.githubusercontent.com/angristan/openvpn-install/master/openvpn-install.sh -o openvpn-install.sh",
      "  chmod +x openvpn-install.sh",
      "  ",
      "  # 設定自動安裝參數",
      "  export AUTO_INSTALL=y",
      "  export APPROVE_INSTALL=y",
      "  export ENDPOINT=${oci_core_instance.vpn_server.public_ip}",
      "  export CLIENT=${var.vpn_client_name}",
      "  export PORT_CHOICE=1",
      "  export PROTOCOL_CHOICE=1",
      "  export DNS=${var.dns_provider}",
      "  export COMPRESSION_ENABLED=n",
      "  export CUSTOMIZE_ENC=n",
      "  export PASS=1",
      "  ",
      "  # 執行安裝",
      "  sudo -E bash openvpn-install.sh",
      "  ",
      "  # 顯示生成的客戶端配置",
      "  echo ''",
      "  echo '✅ OpenVPN 安裝完成！'",
      "  echo '📄 客戶端配置檔內容：'",
      "  echo '================================================'",
      "  sudo cat /root/${var.vpn_client_name}.ovpn",
      "  echo '================================================'",
      "  echo ''",
      "  echo '💡 請將上述配置儲存為 ${var.vpn_client_name}.ovpn 檔案'",
      "fi"
    ]
  }
  
  depends_on = [oci_core_instance.vpn_server]
}