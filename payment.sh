
#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

LOGFILE="/tmp/payment.log"

echo -e "${G}You are the root user${N}"

if [ "$EUID" -ne 0 ]; then
    echo -e "${R}Please run with sudo${N}"
    exit 1
fi

run() {
    local message="$1"
    shift

    echo -ne "${Y}${message}.... ${N}"

    if "$@" >> "$LOGFILE" 2>&1; then
        echo -e "${G}SUCCESS${N}"
    else
        echo -e "${R}FAILURE${N}"
        echo -e "${R}Check log: $LOGFILE${N}"
        exit 1
    fi
}

# Install Python
run "Install Python" dnf install python3 -y

# Create Roboshop user
echo -e "${Y}Roboshop user creation${N}"

if id roboshop >/dev/null 2>&1; then
    echo -e "${G}User already exists${N}"
else
    run "Create roboshop user" useradd --system --home /app --shell /sbin/nologin roboshop
fi

# Create application directory
run "Creating app directory" mkdir -p /app

# Download payment application
run "Downloading files" curl -fL \
https://roboshop-artifacts.s3.amazonaws.com/payment-v3.zip \
-o /tmp/payment.zip

# Unzip files
run "Unzip files" unzip -o /tmp/payment.zip -d /app

# Install requirements
run "Install required packages" pip3 install -r /app/requirements.txt

# Create payment service
echo -e "${Y}Creating payment.service....${N}"

cat > /etc/systemd/system/payment.service <<'EOF'
[Unit]
Description=Payment Service
After=network.target

[Service]
User=roboshop
WorkingDirectory=/app
Environment=CART_HOST=cart.manacars.shop
Environment=CART_PORT=8080
Environment=USER_HOST=user.manacars.shop
Environment=USER_PORT=8080
Environment=AMQP_HOST=rabbitmq.manacars.shop
Environment=AMQP_USER=roboshop
Environment=AMQP_PASS=YOUR_RABBITMQ_PASSWORD
ExecStart=/usr/bin/python3 /app/payment.py
SyslogIdentifier=payment
Restart=always

[Install]
WantedBy=multi-user.target
EOF

chown -R roboshop:roboshop /app

echo -e "${G}payment.service created${N}"

# Reload systemd
run "Daemon reload payment" systemctl daemon-reload

# Enable and start service
run "Enable payment" systemctl enable payment
run "Start payment" systemctl start payment

echo -e "${G}Payment service installation completed${N}"

systemctl status payment --no-pager
