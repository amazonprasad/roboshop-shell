
#!/bin/bash

# Roboshop User Service Installation

DATE=$(date +%F)
SCRIPT_NAME=$(basename "$0")
LOGFILE="/tmp/${SCRIPT_NAME}-${DATE}.log"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Colours
R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

MONGODB_HOST="mongodb.manacars.shop"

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

# Check required files
for FILE in user.service mongodb.repo; do
    if [ ! -f "$SCRIPT_DIR/$FILE" ]; then
        echo -e "${R}Required file missing: $SCRIPT_DIR/$FILE${N}"
        exit 1
    fi
done

# Disable NodeJS
dnf module disable nodejs -y &>> "$LOGFILE"
VALIDATE $? "Disable Nodejs"

# Enable NodeJS 18
dnf module enable nodejs:18 -y &>> "$LOGFILE"
VALIDATE $? "Enable Nodejs"

# Install NodeJS
dnf install nodejs -y &>> "$LOGFILE"
VALIDATE $? "Install Nodejs"

# Create roboshop user
if id roboshop &>> "$LOGFILE"; then
    echo -e "Roboshop user already exists ${Y}SKIPPING${N}"
else
    useradd roboshop
    VALIDATE $? "Roboshop user creation"
fi

# Create application directory
mkdir -p /app
VALIDATE $? "Creating directory app"

# Download application
curl -fL -o /tmp/user.zip \
https://roboshop-artifacts.s3.amazonaws.com/user.zip \
&>> "$LOGFILE"

VALIDATE $? "Downloading user files"

# Change directory
cd /app
VALIDATE $? "Changing directory"

# Extract application
unzip -o /tmp/user.zip &>> "$LOGFILE"
VALIDATE $? "Unzipping files"

# Install npm packages
cd /app
npm install &>> "$LOGFILE"
VALIDATE $? "Installing npm packages"

# Change ownership
chown -R roboshop:roboshop /app
VALIDATE $? "Changing ownership"

# Copy user service
cp "$SCRIPT_DIR/user.service" \
/etc/systemd/system/user.service

VALIDATE $? "Copying user service"

# Reload systemd
systemctl daemon-reload
VALIDATE $? "Daemon reload"

# Enable user service
systemctl enable user &>> "$LOGFILE"
VALIDATE $? "Enable user service"

# Start user service
systemctl restart user &>> "$LOGFILE"
VALIDATE $? "Starting user service"

# Verify user service
systemctl is-active --quiet user
VALIDATE $? "User service status"

# Copy MongoDB repository
cp "$SCRIPT_DIR/mongodb.repo" \
/etc/yum.repos.d/mongo.repo

VALIDATE $? "Copying mongodb repo"

# Install MongoDB shell
dnf install mongodb-org-shell -y &>> "$LOGFILE"
VALIDATE $? "Installing MongoDB shell"

# Check schema file
if [ ! -f /app/schema/user.js ]; then
    echo -e "${R}User schema file not found${N}"
    exit 1
fi

# Load user schema into MongoDB
mongo --host "$MONGODB_HOST" \
</app/schema/user.js &>> "$LOGFILE"

VALIDATE $? "Loading user schema into MongoDB"

echo -e "${G}User installation completed successfully!${N}"
