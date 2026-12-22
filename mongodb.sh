
#!/bin/bash

# Roboshop MongoDB Installation

LOGFILE="/tmp/mongodb.log"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

USERID=$(id -u)

if [ "$USERID" -ne 0 ]; then
    echo "ERROR: Please run this script as root"
    exit 1
else
    echo "You are the root user"
fi

# Copy MongoDB repository

echo "Copying mongodb.repo..."

if cp "$SCRIPT_DIR/mongodb.repo" /etc/yum.repos.d/mongodb.repo &>> "$LOGFILE"; then
    echo "Copying mongodb.repo... SUCCESS"
else
    echo "Copying mongodb.repo... FAILURE"
    echo "Check $LOGFILE"
    exit 1
fi

# Clean and refresh repository metadata

echo "Cleaning yum cache..."

dnf clean all &>> "$LOGFILE"
dnf makecache &>> "$LOGFILE"

if [ $? -ne 0 ]; then
    echo "Repository metadata refresh failed"
    exit 1
fi

# Install MongoDB

echo "Installing MongoDB..."

if dnf install mongodb-org -y &>> "$LOGFILE"; then
    echo "MongoDB installation... SUCCESS"
else
    echo "MongoDB installation... FAILURE"
    echo "Check $LOGFILE"
    exit 1
fi

# Enable MongoDB

echo "Enabling MongoDB service..."

systemctl enable mongod &>> "$LOGFILE"

# Start MongoDB

echo "Starting MongoDB service..."

if systemctl start mongod &>> "$LOGFILE"; then
    echo "MongoDB service started successfully"
else
    echo "MongoDB service startup failed"
    systemctl status mongod -l --no-pager
    exit 1
fi

# Configure MongoDB to listen on all interfaces

echo "Updating MongoDB bind IP..."

sed -i 's/^  bindIp: 127\.0\.0\.1/  bindIp: 0.0.0.0/' /etc/mongod.conf

# Restart MongoDB

if systemctl restart mongod; then
    echo "MongoDB restart... SUCCESS"
else
    echo "MongoDB restart... FAILURE"
    exit 1
fi

# Verify MongoDB

if systemctl is-active --quiet mongod; then
    echo "MongoDB installation completed successfully"
else
    echo "MongoDB is not running"
    exit 1
fi
