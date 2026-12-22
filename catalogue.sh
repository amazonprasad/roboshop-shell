
#!/bin/bash

# Roboshop Catalogue Installation

DATE=$(date +%F)
SCRIPT_NAME=$(basename "$0")
LOGFILE="/tmp/${SCRIPT_NAME}-${DATE}.log"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Colours
R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

# MongoDB hostname
MONGODB_HOST="mongodb.manacars.shop"

# Validation function
VALIDATE() {
    if [ "$1" -ne 0 ]; then
        echo -e "$2....${R}FAILURE${N}"
        echo -e "${Y}Check log: $LOGFILE${N}"
        exit 1
    else
        echo -e "$2....${G}SUCCESS${N}"
    fi
}

# Root user validation
USERID=$(id -u)

if [ "$USERID" -ne 0 ]; then
    echo -e "${R}ERROR: Please run as root${N}"
    exit 1
else
    echo -e "${G}You are the root user${N}"
fi

# Disable NodeJS module
dnf module disable nodejs -y &>> "$LOGFILE"
VALIDATE $? "Disable nodejs"

# Enable NodeJS 18
dnf module enable nodejs:18 -y &>> "$LOGFILE"
VALIDATE $? "Enable nodejs"

# Install NodeJS
dnf install nodejs -y &>> "$LOGFILE"
VALIDATE $? "Installing nodejs"

# Create roboshop user
if id roboshop &>> "$LOGFILE"; then
    echo -e "roboshop user already exists ${Y}SKIPPING${N}"
else
    useradd roboshop
    VALIDATE $? "Roboshop user creation"
fi

# Create application directory
mkdir -p /app
VALIDATE $? "Creating directory"

# Download catalogue application
curl -fL -o /tmp/catalogue.zip \
https://roboshop-artifacts.s3.amazonaws.com/catalogue.zip \
&>> "$LOGFILE"

VALIDATE $? "Downloading files"

# Change directory
cd /app
VALIDATE $? "Change directory"

# Extract files
unzip -o /tmp/catalogue.zip &>> "$LOGFILE"
VALIDATE $? "Unzip files"

# Install npm dependencies
cd /app
npm install &>> "$LOGFILE"
VALIDATE $? "Install npm packages"

# Change ownership
chown -R roboshop:roboshop /app
VALIDATE $? "Change ownership"

# Copy catalogue service
cp "$SCRIPT_DIR/catalogue.service" \
/etc/systemd/system/catalogue.service

VALIDATE $? "Copying catalogue service"

# Reload systemd
systemctl daemon-reload
VALIDATE $? "Daemon reload"

# Enable catalogue service
systemctl enable catalogue &>> "$LOGFILE"
VALIDATE $? "Enable catalogue"

# Start catalogue service
systemctl restart catalogue &>> "$LOGFILE"
VALIDATE $? "Start catalogue"

# Verify service
systemctl is-active --quiet catalogue
VALIDATE $? "Catalogue service status"

# Copy MongoDB repository
cp "$SCRIPT_DIR/mongodb.repo" \
/etc/yum.repos.d/mongo.repo

VALIDATE $? "Copying mongodb.repo"

# Install MongoDB shell
dnf install mongodb-org-shell -y &>> "$LOGFILE"
VALIDATE $? "Install mongodb shell"

# Load catalogue schema
if [ -f /app/schema/catalogue.js ]; then
    mongo --host "$MONGODB_HOST" \
    </app/schema/catalogue.js &>> "$LOGFILE"

    VALIDATE $? "Loading catalogue schema"
else
    echo -e "${R}Catalogue schema file not found${N}"
    exit 1
fi

echo -e "${G}Catalogue installation completed successfully!${N}"
