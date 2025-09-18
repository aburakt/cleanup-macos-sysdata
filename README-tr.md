# macOS System Data Cleanup (Scriptler)

macOS’te “System Data (Other Storage)” alanını güvenle küçültmek için iki kolay script.

## 🚀 Neler Var?
- `scripts/cleanup-macos-sysdata.sh`: Genel sistem verisi temizliği (cache/log/tmp + isteğe bağlı ekler)
- `scripts/cleanup-rn-macos.sh`: React Native geliştiricileri için hazır ayarlı temizlik yapar
- `scripts/install-cleanup.sh`: Komutları tek adımda kurmaya yardımcı olur

> **Güvenli varsayılanlar:** Varsayılan ayarlar sadece kullanıcı alanını (`~/Library`) temizler. Sistem dizinleri isteğe bağlıdır ve bazıları `sudo` isteyebilir.

---

## ⚡ Hızlı Başlangıç (Önerilen Kurulum)
```bash
# Depoyu açın
git clone https://github.com/<kullanici>/macos-sysdata-cleanup.git
cd macos-sysdata-cleanup

# Kurulum sihirbazını çalıştırın (sudo gerekmez)
bash scripts/install-cleanup.sh

# Kurulumdan sonra doğrudan deneyin
cleanup-macos-sysdata --dry-run
cleanup-rn-macos --dry-run
```

Kurulum varsayılan olarak `~/.local/bin` içine iki kısayol ekler: `cleanup-macos-sysdata` ve `cleanup-rn-macos`. Yolunuzda yoksa shell yapılandırmanıza (örn. `~/.zshrc`) otomatik olarak eklenebilir.

### Tercihler
```bash
# Sadece macOS System Data komutu
bash scripts/install-cleanup.sh --only-sysdata

# Sadece React Native komutu
bash scripts/install-cleanup.sh --only-rn

# İkisi birden (varsayılan) veya etkileşimli seçim
bash scripts/install-cleanup.sh --both
bash scripts/install-cleanup.sh   # TTY varsa 1/2/3 sorar
```

### Alternatif: Alias ile Kullanım
```bash
alias cleanup-macos-sysdata="bash ~/path/to/macos-sysdata-cleanup/scripts/cleanup-macos-sysdata.sh"
alias cleanup-rn-macos="bash ~/path/to/macos-sysdata-cleanup/scripts/cleanup-rn-macos.sh"
source ~/.zshrc
```

### Sorun Giderme (Kurulum)
```bash
# "sudo: ./install-cleanup.sh: command not found" görürseniz
bash scripts/install-cleanup.sh

# Çalıştırılabilir yapmak isterseniz
chmod +x scripts/install-cleanup.sh
./scripts/install-cleanup.sh
```

---

## 🧼 Kullanım – Genel Script
En güvenli başlangıç: önce `--dry-run` ile nelerin temizleneceğini görün.
```bash
# Silme yapmadan rapor al
bash scripts/cleanup-macos-sysdata.sh --dry-run

# Varsayılan temizlik (onay istemez)
bash scripts/cleanup-macos-sysdata.sh --yes

# Tarayıcı, Xcode ve Simülatörleri dahil et
bash scripts/cleanup-macos-sysdata.sh --yes --browsers --include-xcode --include-simulators

# Sistem cache/log + Time Machine snapshot (sudo önerilir)
sudo bash scripts/cleanup-macos-sysdata.sh --yes --system-caches --system-logs --tm-local-snapshots

# Örn. 14 günden eski cache/log kayıtlarını temizle
bash scripts/cleanup-macos-sysdata.sh --yes --days 14
```

### Bayraklar (Genel Script)
- `--dry-run`, `--yes|-y`, `--days N`
- `--user-caches/--no-user-caches`, `--logs/--no-logs`, `--tmp/--no-tmp`
- `--system-caches`, `--system-logs`, `--tm-local-snapshots`
- `--include-homebrew`, `--browsers`, `--include-xcode`, `--include-simulators`, `--include-docker`, `--include-ios-backups`

---

## 🧹 Kullanım – React Native Script
```bash
# Kuru koşu (silmeden göster)
scripts/cleanup-rn-macos.sh --dry-run

# Onaysız temizlik
scripts/cleanup-rn-macos.sh --yes

# Proje bazlı build klasörlerini hedefle
scripts/cleanup-rn-macos.sh --yes --project ~/Projects/my-rn-app

# Tüm simülatör disk imajlarını sil (agresif)
scripts/cleanup-rn-macos.sh --yes --wipe-simulators
```

Temizlenen başlıca alanlar:
- Xcode DerivedData ve Simülatör cache/disk/log
- Metro / Watchman geçici dosyaları
- Gradle cache ve Android AVD imajları
- CocoaPods cache/repo ve proje `Pods` klasörü
- npm/yarn/pnpm cache
- (İsteğe bağlı) Homebrew temizliği

---

## ⚠️ Uyarılar
- Sistem dizinlerine erişim gerektiğinde `sudo` kullanın.
- Xcode, Simulator, Gradle, AVD veya Pods temizliğinden sonra ilk build daha uzun sürebilir.
- `--wipe-simulators` tüm simülatör disk imajlarını kalıcı olarak siler.

---

## 🧩 SSS

**Alias neden öneriliyor?**
Scripti `bash` ile çağırarak izinlerle uğraşmadan hızlı kullanım sağlar.

**Ne kadar alan geri kazanırım?**
Kullanıma göre değişir. Özellikle Xcode/Simulator/AVD/Docker verileri hızlı şişer; düzenli temizlikle GB’larca alan kazanılabilir.

---

## 📄 Lisans

MIT — ayrıntılar için [`LICENSE`](LICENSE).

