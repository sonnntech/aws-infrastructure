resource "random_password" "hmac" {
  length  = 48
  special = false
}

resource "aws_ssm_parameter" "hmac_key" {
  name        = "/${var.project}/hmac-key"
  description = "Khóa HMAC dùng cho tokenization. Sinh tự động, không nằm trong mã nguồn"
  type        = "SecureString"
  value       = random_password.hmac.result

  lifecycle {
    ignore_changes = [value]
  }
}
