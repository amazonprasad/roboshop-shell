
#!/bin/bash

# Colours
R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

LOGFILE="/tmp/mongodb.log"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

USERID=$(id -u)

if [ "$USERID" -ne 0 ]; then
    echo -e "${R}ERROR: Please run as root${N}"
    exit 1
else
    echo -e "${G}You are the root user${N}"
fi

# Copy MongoDB repo

echo -e "${Y}Copying mongodb.repo...${N}"

if cp "$SCRIPT_DIR/mongodb.repo" /etc/yum.repos.d/mongodb.repo &>> "$LOGFILE"; then
    echo -e "${G}Copying mongodb.repo... SUCCESS${N}"
else
    echo -e "${R}Copying mongodb.repo... FAILURE${N}"
    exit 1
fi

# Clean cache

echo -e "${Y}Cleaning yum cache...${N}"

if dnf clean all &>> "$LOGFILE"; then
    echo -e "${G}Cleaning yum cache... SUCCESS${N}"
else
    echo -e "${R}Cleaning yum cache... FAILURE${N}"
    exit 1
fi

# Install MongoDB

echo -e "${Y}Installing MongoDB...${N}"

if dnf install mongodb-org -y &>> "$LOGFILE"; then
    echo -e "${G}MongoDB installation... SUCCESS${N}"
else
    echo -e "${R}MongoDB installation... FAILURE${N}"
    exit 1
fi

# Enable MongoDB

echo -e "${Y}Enabling MongoDB...${N}"

if systemctl enable mongod &>> "$LOGFILE"; then
    echo -e "${G}MongoDB enable... SUCCESS${N}"
else
    echo -e "${R}MongoDB enable... FAILURE${N}"
    exit 1
fi

# Start MongoDB

echo -e "${Y}Starting MongoDB...${N}"

if systemctl start mongod &>> "$LOGFILE"; then
    echo -e "${G}MongoDB start... SUCCESS${N}"
else
    echo -e "${R}MongoDB start... FAILURE${N}"
    exit 1
fi

# Update bind IP

echo -e "${Y}Updating MongoDB configuration...${N}"

if sed -i 's/^  bindIp: 127\.0\.0\.1/  bindIp: 0.0.0.0/' /etc/mongod.conf; then
    echo -e "${G}MongoDB configuration... SUCCESS${N}"
else
    echo -e "${R}MongoDB configuration... FAILURE${N}"
    exit 1
fi

# Restart MongoDB

echo -e "${Y}Restarting MongoDB...${N}"

if systemctl restart mongod; then
    echo -e "${G}MongoDB restart... SUCCESS${N}"
else
    echo -e "${R}MongoDB restart... FAILURE${N}"
    exit 1
fi

# Final verification

if systemctl is-active --quiet mongod; then
    echo -e "${G}MongoDB installation completed successfully!${N}"
else
    echo -e "${R}MongoDB is not running!${N}"
    exit 1
fi
