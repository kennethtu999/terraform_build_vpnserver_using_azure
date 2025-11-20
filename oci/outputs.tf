# OCI VPN Server - Outputs Configuration
# 此檔案定義部署完成後要顯示的重要資訊

# ============================================================
# 基本連線資訊
# ============================================================

output "vpn_server_public_ip" {
  description = "VPN 伺服器的公網 IP 位址"
  value       = oci_core_instance.vpn_server.public_ip
}

output "vpn_server_private_ip" {
  description = "VPN 伺服器的私有 IP 位址"
  value       = oci_core_instance.vpn_server.private_ip
}

output "ssh_connection_command" {
  description = "SSH 連線指令"
  value       = "ssh -i ${var.ssh_private_key_path} ubuntu@${oci_core_instance.vpn_server.public_ip}"
}

# ============================================================
# 實例資訊
# ============================================================

output "instance_id" {
  description = "運算實例的 OCID"
  value       = oci_core_instance.vpn_server.id
}

output "instance_name" {
  description = "運算實例的顯示名稱"
  value       = oci_core_instance.vpn_server.display_name
}

output "instance_shape" {
  description = "實例規格"
  value       = oci_core_instance.vpn_server.shape
}

output "instance_region" {
  description = "部署區域"
  value       = var.region
}

output "availability_domain" {
  description = "可用區域"
  value       = oci_core_instance.vpn_server.availability_domain
}

# ============================================================
# 資源規格資訊
# ============================================================

output "instance_specs" {
  description = "實例規格詳細資訊"
  value = {
    ocpus         = var.instance_ocpus
    memory_gb     = var.instance_memory_in_gbs
    boot_disk_gb  = var.boot_volume_size_in_gbs
    architecture  = "ARM (Ampere A1)"
  }
}

# ============================================================
# 網路資訊
# ============================================================

output "vcn_id" {
  description = "VCN 的 OCID"
  value       = oci_core_vcn.vpn_vcn.id
}

output "subnet_id" {
  description = "子網路的 OCID"
  value       = oci_core_subnet.vpn_subnet.id
}

output "security_list_id" {
  description = "安全清單的 OCID"
  value       = oci_core_security_list.vpn_sl.id
}

# ============================================================
# VPN 配置資訊
# ============================================================

output "openvpn_port" {
  description = "OpenVPN 服務埠號"
  value       = var.openvpn_port
}

output "vpn_client_config_location" {
  description = "VPN 客戶端配置檔位置"
  value       = "/root/${var.vpn_client_name}.ovpn"
}

output "vpn_client_config_retrieval" {
  description = "取得 VPN 客戶端配置檔的指令"
  value       = "ssh -i ${var.ssh_private_key_path} ubuntu@${oci_core_instance.vpn_server.public_ip} 'sudo cat /root/${var.vpn_client_name}.ovpn'"
}

# ============================================================
# 成本估算資訊
# ============================================================

output "estimated_monthly_cost" {
  description = "預估每月成本（USD）- 假設 24/7 運行"
  value = {
    compute_cost  = format("$%.2f", var.instance_ocpus * 0.01 * 730)
    memory_cost   = format("$%.2f", var.instance_memory_in_gbs * 0.0015 * 730)
    storage_cost  = format("$%.2f", var.boot_volume_size_in_gbs * 0.0255)
    network_cost  = "$0.00 (前 10TB 免費)"
    total_cost    = format("$%.2f", (var.instance_ocpus * 0.01 * 730) + (var.instance_memory_in_gbs * 0.0015 * 730) + (var.boot_volume_size_in_gbs * 0.0255))
  }
}

# ============================================================
# 使用說明
# ============================================================

output "next_steps" {
  description = "部署完成後的後續步驟"
  value = <<-EOT
  
  ✅ VPN 伺服器部署完成！
  
  📋 後續步驟：
  
  1. 取得 VPN 客戶端配置檔：
     ${format("ssh -i %s ubuntu@%s 'sudo cat /root/%s.ovpn' > %s.ovpn", var.ssh_private_key_path, oci_core_instance.vpn_server.public_ip, var.vpn_client_name, var.vpn_client_name)}
  
  2. 將配置檔匯入您的 OpenVPN 客戶端：
     - macOS: Tunnelblick 或 OpenVPN Connect
     - Windows: OpenVPN GUI
     - iOS/Android: OpenVPN Connect App
  
  3. 連線到 VPN 伺服器並測試
  
  4. 新增更多客戶端（可選）：
     ${format("ssh -i %s ubuntu@%s", var.ssh_private_key_path, oci_core_instance.vpn_server.public_ip)}
     sudo bash openvpn-install.sh
  
  💡 提示：
  - 伺服器 IP: ${oci_core_instance.vpn_server.public_ip}
  - OpenVPN 埠: ${var.openvpn_port}/UDP
  - 預估月費: ${format("$%.2f", (var.instance_ocpus * 0.01 * 730) + (var.instance_memory_in_gbs * 0.0015 * 730) + (var.boot_volume_size_in_gbs * 0.0255))} USD
  - 免費流量: 10TB/月
  
  📚 詳細文件請參閱 README.md
  EOT
}

# ============================================================
# 管理指令
# ============================================================

output "management_commands" {
  description = "常用管理指令"
  value = {
    ssh_login           = "ssh -i ${var.ssh_private_key_path} ubuntu@${oci_core_instance.vpn_server.public_ip}"
    get_vpn_config      = "ssh -i ${var.ssh_private_key_path} ubuntu@${oci_core_instance.vpn_server.public_ip} 'sudo cat /root/${var.vpn_client_name}.ovpn'"
    check_vpn_status    = "ssh -i ${var.ssh_private_key_path} ubuntu@${oci_core_instance.vpn_server.public_ip} 'sudo systemctl status openvpn@server'"
    view_vpn_logs       = "ssh -i ${var.ssh_private_key_path} ubuntu@${oci_core_instance.vpn_server.public_ip} 'sudo journalctl -u openvpn@server -f'"
    add_new_client      = "ssh -i ${var.ssh_private_key_path} ubuntu@${oci_core_instance.vpn_server.public_ip} 'sudo bash openvpn-install.sh'"
  }
}