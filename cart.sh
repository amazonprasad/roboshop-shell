
#!/bin/bash

# Roboshop Cart Installation

DATE=$(date +%F)
SCRIPT_NAME=$(basename "$0")
LOGFILE="/tmp/${SCRIPT_NAME}-${DATE}.log"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Colours
R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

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
    echo -e "${R}ERROR: Please run as root${N}"
    exit 1
fi

echo -e "${G}You are the root user${N}"

# Check required service file
if [ ! -f "$SCRIPT_DIR/cart.service" ]; then
    echo -e "${R}cart.service file not found in $SCRIPT_DIR${N}"
    exit 1
fi

# Disable NodeJS
dnf module disable nodejs -y &>> "$LOGFILE"
VALIDATE $? "Disable nodejs"

# Enable NodeJS 18
dnf module enable nodejs:18 -y &>> "$LOGFILE"
VALIDATE $? "Enable Nodejs"

# Install NodeJS
dnf install nodejs -y &>> "$LOGFILE"
VALIDATE $? "Install Nodejs"

# Create roboshop user
if id roboshop &>> "$LOGFILE"; then
    echo -e "${Y}Roboshop user already exists SKIPPING${N}"
else
    useradd roboshop
    VALIDATE $? "Roboshop user creation"
fi

# Create application directory
mkdir -p /app
VALIDATE $? "Creating directory"

# Download cart application
curl -fL -o /tmp/cart.zip \
https://roboshop-artifacts.s3.amazonaws.com/cart.zip \
&>> "$LOGFILE"

VALIDATE $? "Downloading roboshop files"

# Change directory
cd /app
VALIDATE $? "Changing directory"

# Extract files
unzip -o /tmp/cart.zip &>> "$LOGFILE"
VALIDATE $? "Unzip files"

# Install npm packages
cd /app
npm install &>> "$LOGFILE"
VALIDATE $? "Install npm packages"

# Change ownership
chown -R roboshop:roboshop /app
VALIDATE $? "Changing ownership"

# Copy cart service
cp "$SCRIPT_DIR/cart.service" \
/etc/systemd/system/cart.service

VALIDATE $? "Copying cart service"

# Reload systemd
systemctl daemon-reload
VALIDATE $? "Daemon reload"

# Enable cart service
systemctl enable cart &>> "$LOGFILE"
VALIDATE $? "Enable cart"

# Start cart service
systemctl restart cart &>> "$LOGFILE"
VALIDATE $? "Start cart"

# Verify cart service
systemctl is-active --quiet cart
VALIDATE $? "Cart service status"

echo -e "${G}Cart installation completed successfully!${N}"
