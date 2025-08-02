#!/bin/bash

# Prompt user for variables
read -p "Enter MySQL database name (default: wordpress): " DB_NAME
DB_NAME=${DB_NAME:-wordpress}

read -p "Enter MySQL username (default: wpuser): " DB_USER
DB_USER=${DB_USER:-wpuser}

read -sp "Enter MySQL password: " DB_PASS
echo

read -p "Enter your domain name (e.g. example.com): " DOMAIN
if [[ -z "$DOMAIN" ]]; then
  echo "Domain name is required. Exiting."
  exit 1
fi

echo "Updating packages..."
sudo apt update && sudo apt upgrade -y

echo "Installing Apache, MySQL, PHP, Certbot and required modules..."
sudo apt install apache2 mysql-server php libapache2-mod-php php-mysql php-curl php-gd php-mbstring php-xml php-xmlrpc php-soap php-intl php-zip wget unzip certbot python3-certbot-apache -y

echo "Securing MySQL installation..."
sudo mysql_secure_installation <<EOF

y
$DB_PASS
$DB_PASS
y
y
y
y
EOF

echo "Creating MySQL database and user..."
sudo mysql -u root -p"$DB_PASS" <<EOF
CREATE DATABASE IF NOT EXISTS $DB_NAME DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS';
GRANT ALL PRIVILEGES ON $DB_NAME.* TO '$DB_USER'@'localhost';
FLUSH PRIVILEGES;
EXIT;
EOF

echo "Downloading WordPress..."
cd /tmp
wget https://wordpress.org/latest.tar.gz
tar -xzf latest.tar.gz
sudo rm -rf /var/www/html/*
sudo mv wordpress/* /var/www/html/

echo "Setting permissions..."
sudo chown -R www-data:www-data /var/www/html
sudo find /var/www/html -type d -exec chmod 755 {} \;
sudo find /var/www/html -type f -exec chmod 644 {} \;

echo "Configuring Apache..."
APACHE_CONF="/etc/apache2/sites-available/wordpress.conf"

sudo bash -c "cat > $APACHE_CONF" <<EOL
<VirtualHost *:80>
    ServerAdmin info@$DOMAIN
    ServerName $DOMAIN
    ServerAlias www.$DOMAIN
    DocumentRoot /var/www/html

    <Directory /var/www/html>
        AllowOverride All
    </Directory>

    ErrorLog \${APACHE_LOG_DIR}/wordpress_error.log
    CustomLog \${APACHE_LOG_DIR}/wordpress_access.log combined
</VirtualHost>
EOL

sudo a2ensite wordpress.conf
sudo a2enmod rewrite
sudo systemctl restart apache2

echo "Obtaining SSL certificate with Certbot..."
sudo certbot --apache --non-interactive --agree-tos --email info@$DOMAIN -d $DOMAIN -d www.$DOMAIN

echo "Done! Visit https://$DOMAIN to finish your WordPress setup."
