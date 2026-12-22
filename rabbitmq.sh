
#!/bin/bash

# Roboshop Shipping Installation

DATE=$(date +%F)
SCRIPT_NAME=$(basename "$0")
LOGFILE="/tmp/${SCRIPT_NAME}-${DATE}.log"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Colours
R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

# Configuration
MYSQL_HOST="mysql.manacars.shop"
MYSQL_USER="root"
MYSQL_PASSWORD="${MYSQL_PASSWORD:-}"

# Validation function
VALIDATE() {
    STATUS=$1
    MESSAGE=$2

    if [ "$STATUS" -ne 0 ]; then
        echo -e "$MESSAGE....${R}FAILURE${N}"
        echo -e "${Y}Check log: $LOGFILE${N}"
        exit 1
    else
        echo -e "$MESSAGE....${G}SUCCESS${N}"
    fi
}

# Root validation
if [ "$(id -u)" -ne 0 ]; then
    echo -e "${R}Please run as root${N}"
    exit 1
fi

echo -e "${G}You are the root user${N}"

# Check required files
for FILE in shipping.service; do
    if [ ! -f "$SCRIPT_DIR/$FILE" ]; then
        echo -e "${R}$FILE not found in $SCRIPT_DIR${N}"
        exit 1
    fi
done

# Install Maven
dnf install maven -y &>> "$LOGFILE"
VALIDATE $? "Install maven"

# Create roboshop user
if id roboshop &>> "$LOGFILE"; then
    echo -e "${Y}Roboshop user already exists SKIPPING${N}"
else
    useradd roboshop
    VALIDATE $? "Roboshop user creation"
fi

# Create application directory
mkdir -p /app
VALIDATE $? "Creating app directory"

# Download shipping application
curl -fL -o /tmp/shipping.zip \
https://roboshop-artifacts.s3.amazonaws.com/shipping.zip \
&>> "$LOGFILE"

VALIDATE $? "Downloading files"

# Move to app directory
cd /app
VALIDATE $? "Moving to app directory"

# Extract files
unzip -o /tmp/shipping.zip &>> "$LOGFILE"
VALIDATE $? "Unzip files"

# Build Maven package
cd /app
mvn clean package &>> "$LOGFILE"
VALIDATE $? "Maven clean package"

# Copy JAR file
if [ ! -f /app/target/shipping-1.0.jar ]; then
    echo -e "${R}Shipping JAR file not found${N}"
    exit 1
fi

cp /app/target/shipping-1.0.jar /app/shipping.jar
VALIDATE $? "Copy jar file"

# Change ownership
chown -R roboshop:roboshop /app
VALIDATE $? "Changing ownership"

# Copy shipping service
cp "$SCRIPT_DIR/shipping.service" \
/etc/systemd/system/shipping.service

VALIDATE $? "Copying shipping service"

# Reload systemd
systemctl daemon-reload
VALIDATE $? "Daemon reload shipping"

# Enable shipping
systemctl enable shipping &>> "$LOGFILE"
VALIDATE $? "Enable shipping"

# Install MySQL client
dnf install mysql -y &>> "$LOGFILE"
VALIDATE $? "Install mysql client"

# Check schema
if [ ! -f /app/schema/shipping.sql ]; then
    echo -e "${R}Shipping SQL schema not found${N}"
    exit 1
fi

# Load shipping data
if [ -z "$MYSQL_PASSWORD" ]; then
    echo -e "${R}Set MYSQL_PASSWORD environment variable before running${N}"
    exit 1
fi

mysql -h "$MYSQL_HOST" \
-u"$MYSQL_USER" -p"$MYSQL_PASSWORD" \
< /app/schema/shipping.sql &>> "$LOGFILE"

VALIDATE $? "Loading shipping data"

# Restart shipping
systemctl restart shipping &>> "$LOGFILE"
VALIDATE $? "Restart shipping"

# Verify shipping
systemctl is-active --quiet shipping
VALIDATE $? "Shipping service status"

echo -e "${G}Shipping installation completed successfully!${N}"
