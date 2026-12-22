
#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

LOGFILE="/tmp/dispatch.log"

if [ "$EUID" -ne 0 ]; then
    echo -e "${R}Please run with sudo${N}"
    exit 1
fi

echo -e "${G}You are the root user${N}"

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

# Install Golang
run "Install Golang" dnf install golang -y

# Create Roboshop user
echo -e "${Y}Roboshop user creation${N}"

if id roboshop >/dev/null 2>&1; then
    echo -e "${G}User already exists${N}"
else
    run "Create roboshop user" useradd --system --home /app --shell /sbin/nologin roboshop
fi

# Create directories
run "Creating directories" mkdir -p /app

# Download dispatch application
run "Downloading files" curl -fL \
https://roboshop-artifacts.s3.amazonaws.com/dispatch-v3.zip \
-o /tmp/dispatch.zip

# Unzip files
run "Unzip files" unzip -o /tmp/dispatch.zip -d /app

cd /app

# Initialize Go module if needed
if [ ! -f go.mod ]; then
    run "Go mod init dispatch" go mod init dispatch
fi

# Download dependencies
run "Go get" go mod tidy

# Build application
run "Go build" go build -o /app/dispatch .

# Create systemd service
echo -e "${Y}Creating dispatch.service....${N}"

cat > /etc/systemd/system/dispatch.service <<'EOF'
[Unit]
Description=Dispatch Service
After=network.target

[Service]
User=roboshop
WorkingDirectory=/app
Environment=PORT=8080
ExecStart=/app/dispatch
SyslogIdentifier=dispatch
Restart=always

[Install]
WantedBy=multi-user.target
EOF

chown -R roboshop:roboshop /app

echo -e "${G}dispatch.service created${N}"

# Systemd reload
run "Daemon reload" systemctl daemon-reload

# Enable service
run "Enable dispatch" systemctl enable dispatch

# Start service
run "Start dispatch" systemctl start dispatch

echo -e "${G}Dispatch installation completed${N}"

systemctl status dispatch --no-pager
