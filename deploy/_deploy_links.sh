#!/bin/sh
set -e
TS=20261204-0830
SITE=/var/www/sites/rex.moscow
NEW=/var/www/sites/.rex-new-$TS
TAR=/tmp/rex-$TS.tar.gz

test -f "$TAR" || { echo "нет архива $TAR"; exit 1; }
rm -rf "$NEW"; mkdir -p "$NEW"
tar -xzf "$TAR" -C "$NEW"
echo "распаковано: $(find "$NEW" -type f | wc -l) файлов"
chown -R www-data:www-data "$NEW"
chmod -R u+rwX,go+rX,go-w "$NEW"
if [ -d "$SITE" ]; then mv "$SITE" "$SITE.old-$TS"; echo "старый каталог -> $SITE.old-$TS"; fi
mv "$NEW" "$SITE"
echo "новый каталог на месте"
nginx -t 2>&1 | tail -2
systemctl reload nginx
echo "nginx reloaded"
sleep 1

R="--resolve rex.moscow:443:127.0.0.1"
echo "--- сквозных ссылок нет: проверяем, что блок не в шапке/подвале ---"
curl -sk $R https://rex.moscow/ | grep -c uzloteka || echo "  на главной: 0 (ожидаемо)"
echo "--- страницы со ссылками ---"
for u in /gidroshponka-reks-p-4 /gidroizolyaciya-tonnelej-podzemnyh-sooruzhenij /sp-63-13330-2018-betonnye-konstrukcii-obzor; do
  n=$(curl -sk $R "https://rex.moscow$u" | grep -c "uzloteka.ru")
  code=$(curl -sk $R -o /dev/null -w '%{http_code}' "https://rex.moscow$u")
  echo "  $u : http=$code ссылок=$n"
done
echo "--- версия css и общий счёт страниц ---"
curl -sk $R https://rex.moscow/ | grep -o 'site.css?v=[0-9]*'
echo "  html на сервере: $(ls "$SITE"/*.html | wc -l)"

cd /var/www/sites
last=$(ls -d rex.moscow.old-* | sort | tail -1)
for d in rex.moscow.old-*; do [ "$d" = "$last" ] && continue; rm -rf "$d"; echo "удалён резерв: $d"; done
rm -f /tmp/rex-*.tar.gz /tmp/rex-deploy.sh
df -h /var | tail -1
