#!/bin/bash

# Ce script installe PowerDNS + PowerDNS-Admin (CentOS / RHEL 8+)

# ----------------------------
# 1. Préparation du système
# ----------------------------

sudo dnf update -y
sudo dnf install -y epel-release
sudo setenforce 0
sudo sed -i 's/^SELINUX=.*/SELINUX=permissive/g' /etc/selinux/config
cat /etc/selinux/config | grep SELINUX=

# ----------------------------
# 2. Installation de MariaDB
# ----------------------------

sudo dnf install -y mariadb-server mariadb
sudo systemctl enable --now mariadb

# Étapes manuelles nécessaires ici :
echo "⚠️ Lancer : sudo mysql_secure_installation manuellement puis appuyer sur Entrée pour continuer..."
read -p "Appuyer sur Entrée pour continuer une fois terminé..."

# ----------------------------
# 3. Configuration de la base PowerDNS
# ----------------------------

echo "⚠️ Connexion à MySQL pour créer la base. Entrer le mot de passe root MySQL si demandé."
sudo mysql -u root -p <<'EOF'
CREATE DATABASE powerdns;
GRANT ALL ON powerdns.* TO 'powerdns_user'@'%' IDENTIFIED BY 'Strongpassword';
FLUSH PRIVILEGES;
USE powerdns;

CREATE TABLE domains (
    id              INT AUTO_INCREMENT,
    name            VARCHAR(255) NOT NULL,
    master          VARCHAR(128) DEFAULT NULL,
    last_check      INT DEFAULT NULL,
    type            VARCHAR(6) NOT NULL,
    options         VARCHAR(255) DEFAULT NULL,
    catalog         VARCHAR(128) DEFAULT NULL,
    notified_serial INT DEFAULT NULL,
    account         VARCHAR(40) DEFAULT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8;

CREATE UNIQUE INDEX name_index ON domains(name);

CREATE TABLE records (
   id                    BIGINT AUTO_INCREMENT,
   domain_id             INT DEFAULT NULL,
   name                  VARCHAR(255) DEFAULT NULL,
   type                  VARCHAR(10) DEFAULT NULL,
   content               VARCHAR(64000) DEFAULT NULL,
   ttl                   INT DEFAULT NULL,
   prio                  INT DEFAULT NULL,
   change_date           INT DEFAULT NULL,
   disabled              TINYINT(1) DEFAULT 0,
   ordername             VARCHAR(255) BINARY DEFAULT NULL,
   auth                  TINYINT(1) DEFAULT 1,
   PRIMARY KEY (id)
) Engine=InnoDB;

CREATE INDEX nametype_index ON records(name,type);
CREATE INDEX domain_id ON records(domain_id);
CREATE INDEX recordorder ON records (domain_id, ordername);

CREATE TABLE supermasters (
   ip                    VARCHAR(64) NOT NULL,
   nameserver            VARCHAR(255) NOT NULL,
   account               VARCHAR(40) NOT NULL,
   PRIMARY KEY (ip, nameserver)
) Engine=InnoDB;

CREATE TABLE comments (
   id                    INT AUTO_INCREMENT,
   domain_id             INT NOT NULL,
   name                  VARCHAR(255) NOT NULL,
   type                  VARCHAR(10) NOT NULL,
   modified_at           INT NOT NULL,
   account               VARCHAR(40) NOT NULL,
   comment               VARCHAR(64000) NOT NULL,
   PRIMARY KEY (id)
) Engine=InnoDB;

CREATE INDEX comments_domain_id_idx ON comments (domain_id);
CREATE INDEX comments_name_type_idx ON comments (name, type);
CREATE INDEX comments_order_idx ON comments (domain_id, modified_at);

CREATE TABLE domainmetadata (
   id                    INT AUTO_INCREMENT,
   domain_id             INT NOT NULL,
   kind                  VARCHAR(32),
   content               TEXT,
   PRIMARY KEY (id)
) Engine=InnoDB;

CREATE INDEX domainmetadata_idx ON domainmetadata (domain_id, kind);

CREATE TABLE cryptokeys (
   id                    INT AUTO_INCREMENT,
   domain_id             INT NOT NULL,
   flags                 INT NOT NULL,
   active                BOOL,
   content               TEXT,
   PRIMARY KEY(id)
) Engine=InnoDB;

CREATE INDEX domainidindex ON cryptokeys(domain_id);

CREATE TABLE tsigkeys (
   id                    INT AUTO_INCREMENT,
   name                  VARCHAR(255),
   algorithm             VARCHAR(50),
   secret                VARCHAR(255),
   PRIMARY KEY (id)
) Engine=InnoDB;

CREATE UNIQUE INDEX namealgoindex ON tsigkeys(name, algorithm);
SHOW TABLES;
QUIT;
EOF

# ----------------------------
# 4. DNS + Backend + Configuration
# ----------------------------

sudo systemctl stop systemd-resolved
sudo systemctl disable systemd-resolved
ls -lh /etc/resolv.conf
sudo unlink /etc/resolv.conf
echo "nameserver 8.8.8.8" | sudo tee /etc/resolv.conf

sudo systemctl disable dnsmasq
sudo systemctl stop dnsmasq
sudo service NetworkManager restart
sudo killall dnsmasq

sudo dnf -y install pdns pdns-backend-mysql bind-utils

echo "⚠️ Modifier manuellement : sudo vim /etc/pdns/pdns.conf (voir instructions dans le script original)."
read -p "Appuyer sur Entrée quand c'est fait..."

sudo systemctl stop pdns.service
sudo killall -9 pdns_server
sudo systemctl enable --now pdns

sudo ss -alnp4 | grep pdns
sudo firewall-cmd --add-service=dns --permanent
sudo firewall-cmd --reload

dig @127.0.0.1

# ----------------------------
# 5. Environnement PowerDNS-Admin
# ----------------------------

sudo dnf -y install http://rpms.remirepo.net/enterprise/remi-release-8.rpm
sudo dnf config-manager --set-enabled powertools

sudo dnf -y install python39 python39-devel python39-pip gcc postgresql-devel
sudo dnf -y install mariadb-connector-c-devel
sudo dnf install git xmlsec1 openldap-devel libxslt-devel libffi-devel cyrus-sasl-devel libtool-ltdl-devel
sudo pip3.9 install virtualenv flask

curl -sL https://rpm.nodesource.com/setup_18.x | sudo -E bash -
sudo yum install -y nodejs

curl -sL https://dl.yarnpkg.com/rpm/yarn.repo | sudo tee /etc/yum.repos.d/yarn.repo
sudo yum install -y yarn

sudo su - <<'EOSU'
git clone https://github.com/ngoduykhanh/PowerDNS-Admin.git /var/www/html/pdns
cd /var/www/html/pdns/

virtualenv -p python3.9 flask
source ./flask/bin/activate
pip install --upgrade pip
pip install -r requirements.txt

export FLASK_APP=powerdnsadmin/__init__.py
flask db upgrade
yarn install --pure-lockfile
flask assets build
deactivate
EOSU

echo "⚠️ Modifier manuellement le fichier default_config.py avec vos paramètres DB."
read -p "Appuyer sur Entrée après la modification..."


# ----------------------------
# 6. Configuration NGINX
# ----------------------------

sudo yum install -y nginx

echo "⚠️ Modifier manuellement le fichier /etc/nginx/conf.d/powerdns-admin.conf avec la conf web."
read -p "Appuyer sur Entrée une fois fait..."

sudo chown -R nginx: /var/www/html/pdns
sudo systemctl restart nginx
sudo firewall-cmd --add-port=80/tcp --permanent
sudo firewall-cmd --reload

# ----------------------------
# 7. Systemd : Service PowerDNS-Admin
# ----------------------------

echo "⚠️ Ajouter manuellement les fichiers systemd :"
echo "- /etc/systemd/system/pdnsadmin.service"
echo "- /etc/systemd/system/pdnsadmin.socket"
read -p "Appuyer sur Entrée une fois fait..."

sudo mkdir /run/pdnsadmin/
echo "d /run/pdnsadmin 0755 pdns pdns -" | sudo tee -a /etc/tmpfiles.d/pdnsadmin.conf

sudo chown -R pdns: /run/pdnsadmin/
sudo chown -R pdns: /var/www/html/pdns/powerdnsadmin/
sudo chown -R pdns:pdns /var/www/html/pdns/powerdnsadmin/static/.webassets-cache
sudo chmod -R 755 /var/www/html/pdns/powerdnsadmin/static/.webassets-cache

sudo systemctl daemon-reload
sudo systemctl enable --now pdnsadmin.service pdnsadmin.socket

systemctl status pdnsadmin.service pdnsadmin.socket

echo "✅ Installation terminée."
