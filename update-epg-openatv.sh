#!/bin/sh
# Morafbi EPG updater - OpenATV fixed
# Run: wget --no-check-certificate -O - https://raw.githubusercontent.com/morafbi/poland-guide/main/update-epg-openatv.sh | sh
set -x
REPO="https://raw.githubusercontent.com/morafbi/poland-guide/main"
echo "[morafbi-epg] OpenATV start..."
mkdir -p /etc/epgimport /media/hdd /tmp /usr/bin
WGET="wget --no-check-certificate -O"
# 1. epg
echo "[morafbi-epg] downloading epg..."
$WGET /tmp/epg.xml.gz "$REPO/epg.xml.gz"
if [ -f /tmp/epg.xml.gz ]; then
  ls -lh /tmp/epg.xml.gz
  gunzip -c /tmp/epg.xml.gz > /media/hdd/epg.xml 2>/tmp/gzerr.log || cp -f /tmp/epg.xml.gz /media/hdd/epg.xml
  echo "[morafbi-epg] gz done"
else
  echo "[morafbi-epg] gz failed, trying xml..."
  $WGET /media/hdd/epg.xml "$REPO/epg.xml"
fi
ls -lh /media/hdd/epg.xml
cp -f /media/hdd/epg.xml /tmp/epg.xml
# 2. sources
$WGET /etc/epgimport/morafbi.sources.xml "$REPO/morafbi.sources.xml"
$WGET /etc/epgimport/morafbi.channels.xml "$REPO/morafbi.channels.xml"
ls -lh /etc/epgimport/morafbi.*
# 3. daily runner for OpenATV
cat > /usr/bin/morafbi-epg-update.sh << 'EOF'
#!/bin/sh
REPO="https://raw.githubusercontent.com/morafbi/poland-guide/main"
WGET="wget --no-check-certificate -O"
$WGET /tmp/epg.xml.gz "$REPO/epg.xml.gz" 2>/dev/null && gunzip -c /tmp/epg.xml.gz > /media/hdd/epg.xml 2>/dev/null || $WGET /media/hdd/epg.xml "$REPO/epg.xml" 2>/dev/null
cp -f /media/hdd/epg.xml /tmp/epg.xml 2>/dev/null
EOF
chmod +x /usr/bin/morafbi-epg-update.sh
# 4. cron OpenATV: /etc/cron/crontabs/root
CRONFILE="/etc/cron/crontabs/root"
mkdir -p /etc/cron/crontabs
touch $CRONFILE
grep -q morafbi-epg-update $CRONFILE 2>/dev/null || echo "10 5 * * * /usr/bin/morafbi-epg-update.sh" >> $CRONFILE
echo "[morafbi-epg] cron file:"
cat $CRONFILE
# restart cron OpenATV ways
/etc/init.d/busybox-cron restart 2>/dev/null || /etc/init.d/crond restart 2>/dev/null || /etc/init.d/cron restart 2>/dev/null || killall -HUP crond 2>/dev/null || true
echo "[morafbi-epg] DONE. Open EPGImport -> Morafbi -> Import"
set +x
