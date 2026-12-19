
#!/bin/bash

DATE=$(date +%F)
SCRIPT_NAME=$(basename "$0")
LOGFILE="/tmp/${SCRIPT_NAME}-${DATE}.log"
USERID=$(id -u)

Mongodb_Host=mongodb.manacars.shop

R="\e[31m"
G="\e[32m"
Y="\e[33m"
N="\e[0m"

VALIDATE() {
    if [ "$1" -ne 0 ]; then
        echo -e "$2.... $R FAILURE $N"
        exit 1
    else
        echo -e "$2.... $G SUCCESS $N"
    fi
}

# Root user validation
if [ "$USERID" -ne 0 ]; then
    echo -e "$R ERROR: You are not the root user $N"
    exit 1
else
    echo -e "$G You are the root user $N"
fi

# Configure Erlang repository
curl -fsSL https://packagecloud.io/install/repositories/rabbitmq/erlang/script.rpm.sh | bash &>> "$LOGFILE"
VALIDATE $? "Configure Erlang repository"

# Configure RabbitMQ repository
curl -fsSL https://packagecloud.io/install/repositories/rabbitmq/rabbitmq-server/script.rpm.sh | bash &>> "$LOGFILE"
VALIDATE $? "Configure RabbitMQ repository"

# Install RabbitMQ
dnf install rabbitmq-server -y &>> "$LOGFILE"
VALIDATE $? "Install RabbitMQ"

# Enable and start RabbitMQ
systemctl enable rabbitmq-server &>> "$LOGFILE"
VALIDATE $? "Enable RabbitMQ"

systemctl start rabbitmq-server &>> "$LOGFILE"
VALIDATE $? "Start RabbitMQ"

# Wait for RabbitMQ startup
rabbitmqctl await_startup &>> "$LOGFILE"
VALIDATE $? "RabbitMQ startup"

# Create RabbitMQ user if not already present
if rabbitmqctl list_users | grep -q '^roboshop[[:space:]]'; then
    echo "RabbitMQ user roboshop already exists"
else
    rabbitmqctl add_user roboshop roboshop123 &>> "$LOGFILE"
    VALIDATE $? "User creation"
fi

# Set permissions
rabbitmqctl set_permissions -p / roboshop ".*" ".*" ".*" &>> "$LOGFILE"
VALIDATE $? "Set permissions"

echo -e "$G RabbitMQ installation completed successfully $N"
echo "Log file: $LOGFILE"
