#!/bin/bash

ID=$(id -u)

R="\e[31m"
G="\e[32m"
N="\e[0m"

TIMESTAMP=$(date +%F-%H-%M-%S)
LOGFILE="/tmp/rabbitmq-$TIMESTAMP.log"

VALIDATE() {
    if [ "$1" -ne 0 ]; then
        echo -e "$2 ... $R FAILED $N"
        echo "Check log file: $LOGFILE"
        exit 1
    else
        echo -e "$2 ... $G SUCCESS $N"
    fi
}

if [ "$ID" -ne 0 ]; then
    echo -e "$R ERROR:: Please run this script with root access $N"
    exit 1
else
    echo "You are root user"
fi

# Download Erlang repository

curl -s https://packagecloud.io/install/repositories/rabbitmq/erlang/script.rpm.sh | bash &>> "$LOGFILE"
VALIDATE $? "Downloading Erlang repository"

# Download RabbitMQ repository

curl -s https://packagecloud.io/install/repositories/rabbitmq/rabbitmq-server/script.rpm.sh | bash &>> "$LOGFILE"
VALIDATE $? "Downloading RabbitMQ repository"

# Install RabbitMQ server

dnf install rabbitmq-server -y &>> "$LOGFILE"
VALIDATE $? "Installing RabbitMQ server"

# Enable RabbitMQ service

systemctl enable rabbitmq-server &>> "$LOGFILE"
VALIDATE $? "Enabling RabbitMQ server"

# Start RabbitMQ service

systemctl start rabbitmq-server &>> "$LOGFILE"
VALIDATE $? "Starting RabbitMQ server"

# Wait for RabbitMQ startup

rabbitmqctl await_startup &>> "$LOGFILE"
VALIDATE $? "RabbitMQ startup"

# Create RabbitMQ user

if rabbitmqctl list_users 2>/dev/null | grep -q '^roboshop[[:space:]]'; then
    echo "roboshop user already exists - SKIPPING"
else
    rabbitmqctl add_user roboshop roboshop123 &>> "$LOGFILE"
    VALIDATE $? "Creating RabbitMQ user"
fi

# Set RabbitMQ permissions

rabbitmqctl set_permissions -p / roboshop ".*" ".*" ".*" &>> "$LOGFILE"
VALIDATE $? "Setting RabbitMQ permissions"

echo -e "$G RabbitMQ setup completed successfully $N"
echo "Log file: $LOGFILE"
