#!/bin/sh
set -e
TS=20261215-1100
SITE=/var/www/sites/rex.moscow
NEW=/var/www/sites/.rex-new-$TS
TAR=/tmp/rex-$TS.tar.gz
CONF=/etc/nginx/sites-available/delivery-rex.moscow-ssl.conf

test -f "$TAR" || { echo "нет архива $TAR"; exit 1; }
rm -rf "$NEW"; mkdir -p "$NEW"
tar -xzf "$TAR" -C "$NEW"
echo "распаковано: $(find "$NEW" -type f | wc -l) файлов"
chown -R www-data:www-data "$NEW"
chmod -R u+rwX,go+rX,go-w "$NEW"
if [ -d "$SITE" ]; then mv "$SITE" "$SITE.old-$TS"; echo "старый каталог -> $SITE.old-$TS"; fi
mv "$NEW" "$SITE"
echo "новый каталог на месте"

# nginx: 301 для снятой позиции и опустевшего раздела
if grep -q "gidroizolyacionnaya-membrana-mvr" "$CONF"; then
  echo "правило для мембраны уже есть"
else
  cp -a "$CONF" "$CONF.bak-$TS"
  awk '
    /rewrite \^\/hacut-ochistitel-2/ {
      print
      print "    # снят с сайта 15.12.2026 по решению клиента — 301 на главную"
      print "    rewrite ^/gidroizolyacionnaya-membrana-mvr/?$ / permanent;"
      print "    # раздел «Геомембраны» опустел после снятия мембраны MBP"
      print "    rewrite ^/geomembrany/?$ /gidroizolyaciya-betona permanent;"
      next
    }
    { print }
  ' "$CONF" > /tmp/rex-ssl-new.conf
  mv /tmp/rex-ssl-new.conf "$CONF"
  chown root:root "$CONF"; chmod 644 "$CONF"
  echo "правила добавлены"
fi
nginx -t 2>&1 | tail -2
systemctl reload nginx
echo "nginx reloaded"
sleep 1

R="--resolve rex.moscow:443:127.0.0.1"
echo "--- 301 снятой позиции ---"
curl -sk $R -o /dev/null -w '  /gidroizolyacionnaya-membrana-mvr -> %{http_code} %{redirect_url}\n' \
  https://rex.moscow/gidroizolyacionnaya-membrana-mvr
curl -sk $R -o /dev/null -w '  /geomembrany -> %{http_code} %{redirect_url}\n' \
  https://rex.moscow/geomembrany
echo "--- карточки нет ---"
curl -sk $R https://rex.moscow/sitemap.xml -o /tmp/sm.xml -w '  sitemap http=%{http_code} bytes=%{size_download}\n'
echo "  URL в sitemap: $(grep -o '<loc>' /tmp/sm.xml | wc -l)"
echo "  мембраны в sitemap: $(grep -c 'membrana-mvr' /tmp/sm.xml || true)"
echo "--- ключевые страницы ---"
for u in / /shop /gidroizolyaciya-betona /gidroshponka-reks-p-4; do
  echo "  $u : $(curl -sk $R -o /dev/null -w '%{http_code}' https://rex.moscow$u)"
done
rm -f /tmp/sm.xml

cd /var/www/sites
last=$(ls -d rex.moscow.old-* | sort | tail -1)
for d in rex.moscow.old-*; do [ "$d" = "$last" ] && continue; rm -rf "$d"; done
rm -f /tmp/rex-*.tar.gz /tmp/rex-deploy.sh
df -h /var | tail -1
