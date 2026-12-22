
#!/bin/bash

# Roboshop MySQL Installation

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
    echo -e "${R}Please run as root${N}"
    exit 1
fi

echo -e "${G}You are the root user${N}"

# Check repository file
if [ ! -f "$SCRIPT_DIR/mysql.repo" ]; then
    echo -e "${R}mysql.repo file not found in $SCRIPT_DIR${N}"
    exit 1
fi

# Disable default MySQL module
dnf module disable mysql -y &>> "$LOGFILE"
VALIDATE $? "Disable mysql"

# Copy MySQL repository
cp "$SCRIPT_DIR/mysql.repo" /etc/yum.repos.d/mysql.repo
VALIDATE $? "Copying mysql repo"

# Clean cache
dnf clean all &>> "$LOGFILE"
VALIDATE $? "Cleaning yum cache"

# Install MySQL
dnf install mysql-community-server -y &>> "$LOGFILE"
VALIDATE $? "Install mysql"

# Enable MySQL
systemctl enable mysqld &>> "$LOGFILE"
VALIDATE $? "Enable mysql"

# Start MySQL
systemctl start mysqld &>> "$LOGFILE"
VALIDATE $? "Start mysql"

# Check MySQL status
systemctl is-active --quiet mysqld
VALIDATE $? "MySQL service status"

# Set MySQL password
mysql -e "ALTER USER 'root'@'localhost' IDENTIFIED BY 'RoboShop@123';" &>> "$LOGFILE"
VALIDATE $? "Set mysql password"

echo -e "${G}MySQL installation completed successfully!${N}"
