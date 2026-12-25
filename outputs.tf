output "bucket_name" {
  description = "Tên bucket S3 vừa tạo"
  value       = aws_s3_bucket.data.id
}

output "instance_id" {
  description = "ID của EC2, dùng cho SSM Session Manager"
  value       = local.instance_id
}

output "public_ip" {
  description = "IP công cộng của EC2"
  value       = local.public_ip
}

output "hmac_param_name" {
  description = "Tên tham số SSM chứa khóa HMAC"
  value       = aws_ssm_parameter.hmac_key.name
}

output "ssh_command" {
  description = "Lệnh kết nối không cần khóa SSH"
  value       = "aws ssm start-session --target ${local.instance_id} --region ${var.region}"
}

output "datahub_url" {
  description = "Địa chỉ DataHub sau khi chạy start-datahub.sh"
  value       = local.create_instance && var.open_ui_ports ? "http://${local.public_ip}:9002" : "dùng SSM port forwarding tới cổng 9002"
}

output "airflow_url" {
  description = "Địa chỉ Airflow sau khi chạy start-airflow.sh"
  value       = local.create_instance && var.open_ui_ports ? "http://${local.public_ip}:8081" : "dùng SSM port forwarding tới cổng 8081"
}

output "huong_dan_tiep_theo" {
  value = <<-EOT
    1. Kết nối:  aws ssm start-session --target ${local.instance_id} --region ${var.region}
    2. Xem log cài đặt:  sudo tail -f /var/log/demo-bootstrap.log
    3. Khi log báo xong, chuyển sang ec2-user:  sudo su - ec2-user
    4. Chạy:  /opt/demo/start-datahub.sh   (mất 5-10 phút)
    5. Sau đó:  /opt/demo/start-airflow.sh
    6. Dừng máy khi không dùng:  aws ec2 stop-instances --instance-ids ${local.instance_id} --region ${var.region}
  EOT
}
