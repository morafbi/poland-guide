#!/bin/sh
# Morafbi EPG updater - GitHub linked
# Run: wget -O - https://raw.githubusercontent.com/morafbi/poland-guide/main/update-epg.sh | sh
# Daily: installs cron 05:10
REPO="https://raw.githubusercontent.com/morafbi/poland-guide/main"
echo "[morafbi-epg] updating..."
mkdir -p /etc/epgimport /media/hdd /tmp /usr/bin
# epg data (try gz then xml)
if wget -O /tmp/epg.xml.gz "$REPO/epg.xml.gz" 2>/dev/null; then
  if gunzip -c /tmp/epg.xml.gz > /media/hdd/epg.xml 2>/dev/null; then
    echo "[morafbi-epg] epg.xml.gz OK"
  else
    cp -f /tmp/epg.xml.gz /media/hdd/epg.xml
  fi
else
  wget -O /media/hdd/epg.xml "$REPO/epg.xml" 2>/dev/null
  echo "[morafbi-epg] epg.xml OK"
fi
cp -f /media/hdd/epg.xml /tmp/epg.xml 2>/dev/null
wget -O /etc/epgimport/morafbi.sources.xml "$REPO/morafbi.sources.xml" 2>/dev/null
wget -O /etc/epgimport/morafbi.channels.xml "$REPO/morafbi.channels.xml" 2>/dev/null
chmod 644 /etc/epgimport/morafbi.* /media/hdd/epg.xml 2>/dev/null
echo "[morafbi-epg] files done"
# install daily runner
cat > /usr/bin/morafbi-epg-update.sh << 'EOF'
#!/bin/sh
REPO="https://raw.githubusercontent.com/morafbi/poland-guide/main"
wget -O /tmp/epg.xml.gz "$REPO/epg.xml.gz" 2>/dev/null && gunzip -c /tmp/epg.xml.gz > /media/hdd/epg.xml 2>/dev/null || wget -O /media/hdd/epg.xml "$REPO/epg.xml" 2>/dev/null
cp -f /media/hdd/epg.xml /tmp/epg.xml 2>/dev/null
EOF
chmod +x /usr/bin/morafbi-epg-update.sh
# cron daily 05:10 (Enigma2)
if [ -d /etc/cron/crontabs ]; then
  grep -q morafbi-epg-update /etc/cron/crontabs/root 2>/dev/null || echo "10 5 * * * /usr/bin/morafbi-epg-update.sh" >> /etc/cron/crontabs/root
  /etc/init.d/crond restart 2>/dev/null; /etc/init.d/busybox-cron restart 2>/dev/null; true
  echo "[morafbi-epg] cron daily 05:10 installed"
else
  echo "[morafbi-epg] no cron dir, skip daily (run command manually)"
fi
echo "[morafbi-epg] DONE. Open EPGImport -> Morafbi PL+DigitAlb -> Import"
