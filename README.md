# Capstone Projek Sistem Operasi — Server Hardening & Backup (NIM 16584)

Dokumentasi konfigurasi layanan jaringan, pengamanan server (*hardening*), serta otomatisasi *backup* dan uji *restore* basis data pada VM Ubuntu Server (`192.168.16.84`).

## Identitas Lingkungan

| Parameter | Nilai |
| :--- | :--- |
| Mahasiswa | Maulana (NIM `16584`) |
| Sistem Operasi | Ubuntu Server (VM — Jaringan Host-Only) |
| IP Server | `192.168.16.84` |
| Domain Layanan | `16584.local`, `admin.16584.local` |
| Database Utama | MariaDB (`db_16584`, tabel `mahasiswa`) |

## Arsitektur Sistem

```mermaid
flowchart LR
    Host["Windows Host<br/>192.168.16.2<br/>(SSH / Browser / FTP)"]

    subgraph VM["Ubuntu Server VM (192.168.16.84 - Host-Only)"]
        UFW["UFW Firewall<br/>Default: Deny In / Allow Out"]
        F2B["Fail2ban<br/>Jail: sshd (bantime 10m, maxretry 5)"]

        SSH["OpenSSH Server :22/tcp<br/>Ed25519 Key Only"]
        DNS["BIND9 DNS :53/tcp,udp<br/>16584.local & Reverse"]
        WEB["Apache2 + PHP :80/tcp<br/>16584.local & admin.16584.local"]
        MAIL["Postfix :25/tcp & Dovecot :143/tcp<br/>Webmail: Roundcube"]
        FTP["vsftpd :21/tcp<br/>Passive :40000-40100/tcp"]
        DB["MariaDB :3306 (Local Only)<br/>db_16584 (tabel: mahasiswa)"]
        CRON["Cron 02:00 UTC + backup_db.sh<br/>Auth: /root/.my.cnf (600)"]
        BAK["/var/backups/db_16584/<br/>Arsip .sql.gz (Retensi 7 Hari)"]
    end

    Host -->|"22, 53, 80, 25, 143, 21, 40000-40100"| UFW
    UFW --> SSH
    SSH -.->|"systemd journal"| F2B
    UFW --> DNS
    UFW --> WEB
    UFW --> MAIL
    UFW --> FTP
    WEB -->|"localhost"| DB
    MAIL -->|"localhost"| DB
    CRON -->|"mariadb-dump + gzip"| DB
    CRON --> BAK
```

## Ringkasan Implementasi

### 1. Server Hardening
* **UFW Firewall (`hardening/ufw-status.txt`):** Aktif saat *boot* dengan kebijakan bawaan `deny (incoming)` dan `allow (outgoing)`. Hanya membuka port layanan yang dibutuhkan (`21/tcp`, `22/tcp`, `25/tcp`, `53/tcp`, `53/udp`, `80/tcp`, `143/tcp`, `40000:40100/tcp` untuk IPv4/IPv6). Port MariaDB (`3306`) ditutup dari akses luar.
* **Fail2ban (`hardening/jail.local`):** Layanan `fail2ban` aktif memantau journal `systemd` untuk jail `sshd` (port `22`) dengan `bantime = 10m` (`600` detik), `findtime = 10m` (`600` detik), dan `maxretry = 5`.
* **SSH Key Authentication (`hardening/01-hardening.conf`):** Autentikasi hanya mengizinkan kunci publik **Ed25519** (`PubkeyAuthentication yes`), dengan `PermitRootLogin no`, `PasswordAuthentication no`, dan `KbdInteractiveAuthentication no`. Percobaan login tanpa kunci ditolak dengan `Permission denied (publickey)`.

### 2. Backup Otomatis & Uji Restore Database
* **Skrip Backup (`backup/backup_db.sh`):** Menjalankan `mariadb-dump --single-transaction --routines --triggers` pada `db_16584`, mengompresi hasil ke `.sql.gz` dengan `umask 077` serta file sementara (`trap` otomatis menghapus file sementara jika terjadi kegagalan), dan menghapus arsip berusia lebih dari 7 hari.
* **Keamanan Kredensial:** Akun `root@localhost` MariaDB menggunakan plugin `mysql_native_password` dengan kredensial yang dibaca dari `/root/.my.cnf` berizin `600` (tidak disimpan di dalam skrip maupun repositori).
* **Jadwal Cron (`backup/root-crontab.txt`):** Berjalan otomatis setiap hari pukul `02:00 UTC` (`09:00 WIB`) dengan log ke `/var/log/backup_db.log`, telah diuji menggunakan *environment* minimal Cron (`env -i HOME=/root PATH=/usr/bin:/bin`).
* **Uji Restore:** Arsip `.sql.gz` dipulihkan ke basis data uji terpisah (`db_16584_restore_test`) dan diverifikasi memiliki jumlah baris serta isi tabel `mahasiswa` yang identik dengan `db_16584`.

## Struktur Repositori

```text
capstone-so-16584/
├── .gitignore
├── README.md
├── backup/
│   ├── backup_db.sh
│   └── root-crontab.txt
├── configs/
│   ├── 16584.local.conf
│   ├── admin.16584.local.conf
│   ├── db.16584
│   ├── db.192
│   ├── dovecot-10-auth.conf
│   ├── dovecot-10-mail.conf
│   ├── dovecot.conf
│   ├── main.cf
│   ├── named.conf.local
│   ├── roundcube-config.inc.php
│   └── vsftpd.conf
└── hardening/
    ├── 01-hardening.conf
    ├── jail.local
    └── ufw-status.txt
```

## Catatan Keamanan
Seluruh data sensitif pada berkas konfigurasi (seperti `des_key` dan `smtp_pass` pada `configs/roundcube-config.inc.php`) telah disamarkan (`REDACTED`). Kunci privat SSH, `/root/.my.cnf`, berkas dump `.sql.gz`, dan kredensial basis data aplikasi dikecualikan melalui `.gitignore`.
