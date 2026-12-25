#!/bin/bash
set -euxo pipefail
exec > >(tee -a /var/log/demo-bootstrap.log) 2>&1

echo "=== Bat dau cai dat $(date -Is) ==="

# Swap 4GB: DataHub va Airflow chay chung tren may 8GB RAM
if [ ! -f /swapfile ]; then
  dd if=/dev/zero of=/swapfile bs=1M count=4096
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo "/swapfile none swap sw 0 0" >> /etc/fstab
fi

dnf update -y
dnf install -y docker git jq gcc \
  python${python_version} python${python_version}-pip python${python_version}-devel

systemctl enable --now docker
usermod -aG docker ec2-user

DOCKER_PLUGINS=/usr/local/lib/docker/cli-plugins
mkdir -p "$DOCKER_PLUGINS"
curl -fsSL https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64 \
  -o "$DOCKER_PLUGINS/docker-compose"
chmod +x "$DOCKER_PLUGINS/docker-compose"

mkdir -p /opt/demo
cd /opt/demo

# --- venv rieng cho DataHub CLI va ingestion ---------------------------------
# Tach rieng vi acryl-datahub ghim nhieu phien ban xung dot voi Airflow.
python${python_version} -m venv venv-datahub
./venv-datahub/bin/pip install --upgrade pip wheel
./venv-datahub/bin/pip install "acryl-datahub[datahub-rest]"

# --- venv cho Airflow va code cua de tai -------------------------------------
# Airflow phai cai TRUOC va kem constraint file. Neu cai sau, no se ha cap
# pandas va numpy cua cac goi da cai, lam presidio hong.
python${python_version} -m venv venv
./venv/bin/pip install --upgrade pip wheel

CONSTRAINT="https://raw.githubusercontent.com/apache/airflow/constraints-${airflow_version}/constraints-${python_version}.txt"
./venv/bin/pip install "apache-airflow==${airflow_version}" --constraint "$CONSTRAINT"

./venv/bin/pip install boto3 pandas pyarrow pyyaml numpy faker matplotlib pytest requests
./venv/bin/pip install presidio-analyzer presidio-anonymizer
./venv/bin/python -m spacy download en_core_web_lg || \
  echo "CANH BAO: tai model spacy that bai, chay lai thu cong truoc khi dung Presidio"

# --- bien moi truong ---------------------------------------------------------
cat > /opt/demo/env.sh <<'ENVEOF'
export DEMO_BUCKET="__BUCKET__"
export AWS_DEFAULT_REGION="__REGION__"
export DEMO_HMAC_PARAM="__HMAC_PARAM__"
export DATAHUB_GMS_URL="http://localhost:8080"
export AIRFLOW_HOME=/opt/demo/airflow
export AIRFLOW__WEBSERVER__WEB_SERVER_PORT=8081
export AIRFLOW__API__PORT=8081
export PATH=/opt/demo/venv/bin:$PATH
ENVEOF
sed -i "s|__BUCKET__|${bucket}|; s|__REGION__|${region}|; s|__HMAC_PARAM__|${hmac_param}|" /opt/demo/env.sh

# --- script tien ich ---------------------------------------------------------
cat > /opt/demo/start-datahub.sh <<'DHEOF'
#!/bin/bash
set -euo pipefail
echo "Khoi dong DataHub, lan dau mat 5-10 phut de keo anh docker..."
/opt/demo/venv-datahub/bin/datahub docker quickstart
TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token \
  -H 'X-aws-ec2-metadata-token-ttl-seconds: 60')
IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4 \
  -H "X-aws-ec2-metadata-token: $TOKEN")
echo "Xong. Mo http://$IP:9002  (tai khoan datahub / datahub)"
DHEOF

cat > /opt/demo/start-airflow.sh <<'AFEOF'
#!/bin/bash
set -euo pipefail
source /opt/demo/env.sh
mkdir -p "$AIRFLOW_HOME/dags"
nohup airflow standalone > /opt/demo/airflow.log 2>&1 &
sleep 5
echo "Airflow dang khoi dong, xem tien trinh: tail -f /opt/demo/airflow.log"
echo "Mat khau admin nam o $AIRFLOW_HOME/standalone_admin_password.txt"
echo "hoac $AIRFLOW_HOME/simple_auth_manager_passwords.json.generated tuy phien ban."
echo "LUU Y: DataHub da chiem cong 8080, Airflow dat o cong 8081."
AFEOF

cat > /opt/demo/stop-all.sh <<'STEOF'
#!/bin/bash
pkill -f airflow || true
/opt/demo/venv-datahub/bin/datahub docker quickstart --stop || true
echo "Da dung dich vu. Nho dung ca EC2 tu may cua ban de khoi tinh tien."
STEOF

chmod +x /opt/demo/*.sh
chown -R ec2-user:ec2-user /opt/demo
echo "source /opt/demo/env.sh" >> /home/ec2-user/.bashrc

touch /opt/demo/BOOTSTRAP_DONE
echo "=== Cai dat xong $(date -Is) ==="
echo "Chay: /opt/demo/start-datahub.sh  roi  /opt/demo/start-airflow.sh"
