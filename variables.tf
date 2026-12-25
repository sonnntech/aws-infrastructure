variable "region" {
  description = "Vùng AWS triển khai"
  type        = string
  default     = "ap-southeast-1"
}

variable "project" {
  description = "Tiền tố đặt tên cho mọi tài nguyên"
  type        = string
  default     = "pii-sharing-demo"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,32}$", var.project))
    error_message = "Chỉ dùng chữ thường, số và dấu gạch ngang, dài 3-32 ký tự."
  }
}

variable "owner" {
  description = "Tên hoặc mã học viên, dùng để gắn tag"
  type        = string
}

variable "my_ip_cidr" {
  description = "IP công cộng của bạn dạng CIDR, ví dụ 113.22.45.67/32. Lấy bằng: curl -s https://checkip.amazonaws.com"
  type        = string

  validation {
    condition     = var.my_ip_cidr != "0.0.0.0/0"
    error_message = "Không mở cho toàn Internet. Dùng IP của bạn với /32."
  }
}

variable "existing_instance_id" {
  description = "ID của EC2 có sẵn muốn dùng lại, ví dụ i-0123456789abcdef0. Để trống thì tạo máy mới. Máy phải có sẵn instance profile"
  type        = string
  default     = ""

  validation {
    condition     = can(regex("^(i-[0-9a-f]{8,17})?$", var.existing_instance_id))
    error_message = "ID của EC2 có dạng i- kèm 8-17 ký tự hex, hoặc để trống."
  }
}

variable "instance_type" {
  description = "m7i-flex.large (2 vCPU, 8GB) là cỡ lớn nhất dùng được ở AWS Free plan. Tài khoản Paid plan có thể dùng t3.xlarge (16GB) cho thoải mái"
  type        = string
  default     = "m7i-flex.large"
}

variable "root_volume_gb" {
  description = "Dung lượng ổ gốc. Ảnh docker của DataHub chiếm khoảng 15GB"
  type        = number
  default     = 50
}

variable "airflow_version" {
  description = "Phiên bản Airflow cài qua pip. Kiểm tra bản hiện hành trước khi chạy"
  type        = string
  default     = "2.10.5"
}

variable "python_version" {
  description = "Phiên bản Python dùng cho constraint file của Airflow"
  type        = string
  default     = "3.11"
}

variable "open_ui_ports" {
  description = "Mở cổng 9002 (DataHub) và 8081 (Airflow) cho my_ip_cidr. Đặt false nếu chỉ dùng SSM port forwarding"
  type        = bool
  default     = true
}

variable "alert_email" {
  description = "Email nhận cảnh báo chi phí. Để trống thì không tạo budget"
  type        = string
  default     = ""
}

variable "budget_limit_usd" {
  description = "Ngưỡng chi phí hàng tháng, cảnh báo ở mức 80 phần trăm"
  type        = number
  default     = 30
}

variable "results_expire_days" {
  description = "Số ngày trước khi tự xóa tiền tố results/"
  type        = number
  default     = 30
}
