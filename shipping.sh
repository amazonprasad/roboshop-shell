
#!/bin/bash

set -e

R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

LOGFILE="/tmp/shipping.log"

MYSQL_HOST="mysql.manacars.shop"
MYSQL_USER="shipping"
MYSQL_PASSWORD='RoboShop@1'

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

# Install Maven
run "Install Maven" dnf install maven -y

# Create Roboshop user
if id roboshop >/dev/null 2>&1; then
    echo -e "${G}Roboshop user already exists SKIPPING${N}"
else
    run "Roboshop user creation" useradd --system --home /app --shell /sbin/nologin roboshop
fi

# Create app directory
run "Creating app directory" mkdir -p /app

# Download application
run "Downloading files" curl -fL \
https://roboshop-artifacts.s3.amazonaws.com/shipping-v3.zip \
-o /tmp/shipping.zip

cd /app

echo -e "${G}Moving to app directory....SUCCESS${N}"

# Unzip application
run "Unzip files" unzip -o /tmp/shipping.zip -d /app

# Maven build
run "Maven clean package" mvn clean package

# Copy JAR
run "Copy jar file" cp /app/target/shipping-1.0.jar /app/shipping.jar

# Ownership
run "Changing ownership" chown -R roboshop:roboshop /app

# Create service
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

run "Daemon reload shipping" systemctl daemon-reload
run "Enable shipping" systemctl enable shipping

# Install MySQL client
run "Install mysql client" dnf install mysql -y

# DNS check
echo -ne "${Y}Checking MySQL DNS.... ${N}"

if getent hosts "$MYSQL_HOST" >/dev/null 2>&1; then
    echo -e "${G}SUCCESS${N}"
else
    echo -e "${R}FAILURE: DNS issue${N}"
    exit 1
fi

# Port check
echo -ne "${Y}Checking MySQL port 3306.... ${N}"

if timeout 5 bash -c "echo > /dev/tcp/$MYSQL_HOST/3306" 2>/dev/null; then
    echo -e "${G}SUCCESS${N}"
else
    echo -e "${R}FAILURE: Port 3306 not reachable${N}"
    exit 1
fi

# MySQL authentication
echo -ne "${Y}Testing MySQL connection.... ${N}"

if mysql --connect-timeout=5 \
    -h "$MYSQL_HOST" \
    -u "$MYSQL_USER" \
    "-p$MYSQL_PASSWORD" \
    -e "SELECT 1;" >> "$LOGFILE" 2>&1; then
    echo -e "${G}SUCCESS${N}"
else
    echo -e "${R}FAILURE: MySQL authentication failed${N}"
    echo -e "${Y}MySQL error details:${N}"
    tail -n 10 "$LOGFILE"
    exit 1
fi

# Schema import
SCHEMA="/app/schema/shipping.sql"

if [ ! -f "$SCHEMA" ]; then
    echo -e "${R}Schema file not found: $SCHEMA${N}"
    exit 1
fi

run "Loading shipping data" mysql \
    -h "$MYSQL_HOST" \
    -u "$MYSQL_USER" \
    "-p$MYSQL_PASSWORD" < "$SCHEMA"

# Restart service
run "Restart shipping" systemctl restart shipping

echo -e "${G}Shipping installation completed successfully${N}"

systemctl status shipping --no-pager
