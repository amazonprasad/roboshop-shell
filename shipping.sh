
#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

LOGFILE="/tmp/shipping.log"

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

# Get MySQL password
if [ -z "$MYSQL_PASSWORD" ]; then
    read -rsp "Enter MySQL root password: " MYSQL_PASSWORD
    echo
fi

if [ -z "$MYSQL_PASSWORD" ]; then
    echo -e "${R}MySQL password is required${N}"
    exit 1
fi

export MYSQL_PASSWORD

# MySQL details
MYSQL_HOST="mysql.manacars.shop"

# Install Maven
run "Install Maven" dnf install maven -y

# Create Roboshop user
if id roboshop >/dev/null 2>&1; then
    echo -e "${G}Roboshop user already exists SKIPPING${N}"
else
    run "Create Roboshop user" useradd --system --home /app --shell /sbin/nologin roboshop
fi

# Create app directory
run "Creating app directory" mkdir -p /app

# Download shipping application
run "Downloading files" curl -fL \
https://roboshop-artifacts.s3.amazonaws.com/shipping-v3.zip \
-o /tmp/shipping.zip

# Move to app directory
cd /app
echo -e "${G}Moving to app directory....SUCCESS${N}"

# Unzip files
run "Unzip files" unzip -o /tmp/shipping.zip -d /app

# Maven build
run "Maven clean package" mvn clean package

# Copy JAR
run "Copy jar file" cp /app/target/shipping-1.0.jar /app/shipping.jar

# Ownership
run "Changing ownership" chown -R roboshop:roboshop /app

# Create service file
echo -e "${Y}Creating shipping.service....${N}"

cat > /etc/systemd/system/shipping.service <<'EOF'
[Unit]
Description=Shipping Service
After=network.target

[Service]
User=roboshop
WorkingDirectory=/app
Environment=CART_ENDPOINT=cart.manacars.shop:8080
Environment=DB_HOST=mysql.manacars.shop
ExecStart=/bin/java -jar /app/shipping.jar
SyslogIdentifier=shipping
Restart=always

[Install]
WantedBy=multi-user.target
EOF

echo -e "${G}Shipping service created${N}"

# Reload systemd
run "Daemon reload shipping" systemctl daemon-reload

# Enable service
run "Enable shipping" systemctl enable shipping

# Install MySQL client
run "Install mysql client" dnf install mysql -y

# Test MySQL connection
echo -ne "${Y}Testing MySQL connection.... ${N}"

if mysql -h "$MYSQL_HOST" -u root -p"$MYSQL_PASSWORD" -e "SELECT 1;" >> "$LOGFILE" 2>&1; then
    echo -e "${G}SUCCESS${N}"
else
    echo -e "${R}FAILURE${N}"
    echo -e "${R}Check MySQL host, password and connectivity${N}"
    exit 1
fi

# Import shipping schema
SCHEMA="/app/schema/shipping.sql"

if [ ! -f "$SCHEMA" ]; then
    echo -e "${R}Schema file not found: $SCHEMA${N}"
    exit 1
fi

run "Loading shipping data" mysql -h "$MYSQL_HOST" -u root "-p$MYSQL_PASSWORD" < "$SCHEMA"

# Start service
run "Restart shipping" systemctl restart shipping

echo -e "${G}Shipping installation completed successfully${N}"

systemctl status shipping --no-pager
