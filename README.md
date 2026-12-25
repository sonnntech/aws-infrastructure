# aws-infrastructure

Hạ tầng AWS cho đề tài **Nghiên cứu giải pháp tự động phát hiện và bảo vệ dữ liệu cá nhân dựa trên chính sách trong quá trình chia sẻ dữ liệu** (Học viện Kỹ thuật Mật mã).

Terraform dựng một EC2 chạy DataHub và Airflow, một bucket S3 chia theo tiền tố, cùng IAM quyền tối thiểu.

## Kiến trúc

```
                 LỚP QUẢN TRỊ
   +--------------------------+  +---------------------------+
   | DataHub (EC2)            |  | Policy registry (S3)      |
   | nhãn PII ở cấp cột       |  | bên nhận x mục đích       |
   +--------------------------+  +---------------------------+
            ^                                ^
            | [1] ingest + gắn nhãn          | [3] đọc nhãn + chính sách
            |                                |
   +------------------+   [2]   +---------------------+
   | Data source (S3) |-------->| Airflow (EC2)       |
   | dữ liệu thô      |   đọc   | mask / hash         |
   +------------------+         | + kiểm tra đầu ra   |
                                +---------------------+
                                     |            |
                            [4] ALLOW|            |[5] BLOCK
                                     v            v
                        +------------------+  +------------------+
                        | Share db (S3)    |  | Quarantine (S3)  |
                        +------------------+  +------------------+
```

## Tài nguyên được tạo

| Tài nguyên | Ghi chú |
|---|---|
| S3 bucket | Chặn truy cập công khai, bật versioning, mã hóa AES256, chính sách chỉ cho phép TLS |
| Tiền tố S3 | `raw/` `policy/` `share/` `quarantine/` `logs/` `results/` |
| Lifecycle | Tự xóa `results/` sau 30 ngày, hủy multipart dở sau 3 ngày |
| EC2 | Amazon Linux 2023, mặc định `m7i-flex.large` (dùng được với Free plan), swap 4GB, ổ gp3 50GB mã hóa, bắt buộc IMDSv2 |
| IAM role | Đọc `raw/` và `policy/`, ghi `share/` `quarantine/` `logs/` `results/`, đọc một tham số SSM |
| SSM Parameter | Khóa HMAC dạng SecureString, sinh tự động |
| Security group | SSH và UI chỉ mở cho IP của bạn |
| Budget | Tùy chọn, cảnh báo qua email ở mức 80% và dự báo 100% |

## Yêu cầu

- Terraform >= 1.6
- AWS CLI đã cấu hình, có quyền tạo EC2, S3, IAM, SSM
- Session Manager plugin nếu muốn kết nối không cần khóa SSH

## Cách dùng

```bash
cp terraform.tfvars.example terraform.tfvars
curl -s https://checkip.amazonaws.com          # lấy IP của bạn
# sửa my_ip_cidr và owner trong terraform.tfvars

terraform init
terraform plan
terraform apply
```

Sau khi `apply` xong:

```bash
aws ssm start-session --target <instance_id> --region <region>
sudo tail -f /var/log/demo-bootstrap.log       # chờ tới dòng "Cai dat xong", rồi Ctrl+C
sudo su - ec2-user                             # bắt buộc: ssm-user không có quyền docker và /opt/demo
/opt/demo/start-datahub.sh                     # lần đầu mất 5-10 phút
/opt/demo/start-airflow.sh
```

## Dùng lại EC2 có sẵn

Đặt `existing_instance_id` trong `terraform.tfvars`. Khi đó Terraform chỉ tạo bucket S3, khóa HMAC và gắn thêm một inline policy vào role của máy, không tạo máy mới. Script `user_data.sh` không chạy trên máy có sẵn, nên phải tự cài phần mềm và điền `DEMO_BUCKET`, `DEMO_HMAC_PARAM` vào `/opt/demo/env.sh` theo `terraform output`.

Nếu máy cũ đã dùng cổng 8080, chạy DataHub với `DATAHUB_MAPPED_GMS_PORT=8085` và đặt `DATAHUB_GMS_URL` theo cổng đó. Các cổng của DataHub quickstart lắng nghe trên mọi giao diện mạng và không bật xác thực, nên chỉ truy cập qua SSM port forwarding, không mở chúng trong nhóm bảo mật.

`terraform destroy` khi đó xóa bucket, khóa và policy, còn máy được giữ nguyên.

## Cổng

| Dịch vụ | Cổng | Ghi chú |
|---|---|---|
| DataHub UI | 9002 | tài khoản `datahub` / `datahub` |
| DataHub GMS | 8080 | nội bộ, không mở ra ngoài |
| Airflow UI | 8081 | đổi khỏi 8080 vì DataHub GMS đã chiếm |

## Chi phí

`m7i-flex.large` khoảng 0,12 USD mỗi giờ ở `ap-southeast-1`, tức khoảng 3 USD một ngày nếu để chạy liên tục. Ở Free plan, tiền này trừ vào credit. Ổ EBS 50GB khoảng 5 USD một tháng và **vẫn tính tiền khi máy đã dừng**.

```bash
# Dừng máy khi không dùng, dữ liệu trên ổ vẫn còn
aws ec2 stop-instances --instance-ids <instance_id> --region <region>
aws ec2 start-instances --instance-ids <instance_id> --region <region>

# Xóa sạch khi xong hẳn
terraform destroy
```

Đặt `alert_email` trong `terraform.tfvars` để nhận cảnh báo khi chi phí vượt ngưỡng.

## Lưu ý an toàn

- `my_ip_cidr` không nhận `0.0.0.0/0`, đã chặn bằng validation.
- Không có access key nào trong mã nguồn. EC2 lấy quyền qua instance profile, code lấy credential qua boto3 default chain.
- Khóa HMAC sinh ngẫu nhiên và lưu ở SSM SecureString. **Khóa này cũng nằm trong file state của Terraform**, nên đừng commit `*.tfstate`. File `.gitignore` đã loại trừ sẵn.
- `force_destroy = true` trên bucket: `terraform destroy` sẽ xóa luôn dữ liệu bên trong. Phù hợp với demo dùng dữ liệu tổng hợp, không dùng cho dữ liệu thật.
- Dùng VPC mặc định của tài khoản cho gọn. Nếu cần tách mạng riêng thì bổ sung sau.

## Chưa kiểm thử

Mã đã qua `terraform validate`, nhưng **chưa `apply` trên tài khoản AWS thật**. Hãy chạy `terraform plan` và đọc kỹ trước khi `apply`.

Hai phiên bản nên kiểm tra lại trước khi dùng, vì đổi khá nhanh:

- `airflow_version` trong `variables.tf`, mặc định `2.10.5`
- Ảnh DataHub quickstart kéo về theo bản mới nhất của `acryl-datahub`

## Ghi chú về phụ thuộc Python

Trên EC2 có hai môi trường ảo tách biệt:

- `/opt/demo/venv-datahub` — CLI và ingestion của DataHub
- `/opt/demo/venv` — Airflow cài trước kèm constraint file, sau đó mới tới pandas, Presidio và các gói của đề tài

Tách như vậy vì `acryl-datahub` ghim nhiều phiên bản xung đột với Airflow. Nếu DAG cần đọc nhãn từ DataHub, **gọi REST API bằng `requests`** thay vì import SDK, để tránh kéo phụ thuộc của DataHub vào môi trường Airflow.
