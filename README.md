# PowerDNS
# PowerDNS + PowerDNS-Admin Installer (CentOS / RHEL 8+)

Ce dépôt fournit un script d'installation automatisée pour déployer **PowerDNS** avec le backend **MariaDB**, et l'interface web **PowerDNS-Admin**, sur des systèmes CentOS ou RHEL 8+.

---

## 🛠️ Contenu du script

Le script Bash installe et configure :

1. ✅ Préparation du système (mises à jour, EPEL, SELinux)
2. ✅ MariaDB + création de la base de données PowerDNS
3. ✅ PowerDNS avec backend MySQL
4. ✅ Installation de PowerDNS-Admin via Git + Flask + Gunicorn
5. ✅ Intégration NGINX
6. ✅ Services systemd pour PowerDNS-Admin

---

## 📋 Prérequis

- Système : CentOS / RHEL 8 ou supérieur
- Accès root (`sudo`)
- Connexion Internet

---

## 🚀 Installation

### 1. Cloner le dépôt

```bash
git clone https://github.com/votre-utilisateur/pdns-installer.git
cd pdns-installer
