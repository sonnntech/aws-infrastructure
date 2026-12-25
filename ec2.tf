data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-6.1-x86_64"
}

data "aws_vpc" "default" {
  default = true
}

resource "aws_security_group" "demo" {
  name        = "${var.project}-sg"
  description = "Truy cap quan tri cho demo DataHub va Airflow"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.demo.id
  description       = "SSH tu IP cua hoc vien"
  cidr_ipv4         = var.my_ip_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "datahub_ui" {
  count             = var.open_ui_ports ? 1 : 0
  security_group_id = aws_security_group.demo.id
  description       = "DataHub UI"
  cidr_ipv4         = var.my_ip_cidr
  from_port         = 9002
  to_port           = 9002
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "airflow_ui" {
  count             = var.open_ui_ports ? 1 : 0
  security_group_id = aws_security_group.demo.id
  description       = "Airflow UI (8080 da bi DataHub GMS chiem)"
  cidr_ipv4         = var.my_ip_cidr
  from_port         = 8081
  to_port           = 8081
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.demo.id
  description       = "Cho phep tai goi va anh docker"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_instance" "demo" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  iam_instance_profile   = aws_iam_instance_profile.ec2.name
  vpc_security_group_ids = [aws_security_group.demo.id]

  metadata_options {
    http_tokens                 = "required"
    http_endpoint               = "enabled"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size           = var.root_volume_gb
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  user_data_replace_on_change = true
  user_data = templatefile("${path.module}/user_data.sh", {
    bucket          = aws_s3_bucket.data.id
    region          = var.region
    hmac_param      = aws_ssm_parameter.hmac_key.name
    airflow_version = var.airflow_version
    python_version  = var.python_version
  })

  tags = { Name = "${var.project}-ec2" }

  # Tham số SSM luôn trỏ tới AMI mới nhất. Không bỏ qua thì một lần apply sau này
  # (ví dụ chỉ để đổi my_ip_cidr) sẽ xóa và tạo lại máy, mất dữ liệu trên ổ.
  lifecycle {
    ignore_changes = [ami]
  }
}
