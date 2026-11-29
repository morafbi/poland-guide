#!/bin/sh
# Morafbi EPG - OpenATV guaranteed (busybox safe)
# No --no-check-certificate needed, auto downloader detect
REPO="https://raw.githubusercontent.com/morafbi/poland-guide/main"
echo "[morafbi] start..."
mkdir -p /etc/epgimport /media/hdd /tmp /usr/bin
# auto downloader: wget -> curl -> python3
DL=""
if command -v wget >/dev/null 2>&1; then DL="wget -O"; fi
if command -v curl >/dev/null 2>&1; then
  # prefer curl -k on ATV (ignores cert, always works)
  DL="curl -kL -o"
fi
get() {
  # $1=url $2=dest
  if echo "$DL" | grep -q curl; then
    curl -kL -o "$2" "$1" 2>/dev/null && return 0
    wget -O "$2" "$1" 2>/dev/null && return 0
  else
    wget -O "$2" "$1" 2>/dev/null && return 0
    curl -kL -o "$2" "$1" 2>/dev/null && return 0
  fi
  python3 -c "import urllib.request,ssl;ssl._create_default_https_context=ssl._create_unverified_context;open('$2','wb').write(urllib.request.urlopen('$1',context=ssl._create_unverified_context(),timeout=30).read())" 2>/dev/null && return 0
  return 1
}
get "$REPO/epg.xml.gz" /tmp/epg.xml.gz
if [ -f /tmp/epg.xml.gz ]; then
  gunzip -c /tmp/epg.xml.gz > /media/hdd/epg.xml 2>/dev/null || cp -f /tmp/epg.xml.gz /media/hdd/epg.xml
else
  get "$REPO/epg.xml" /media/hdd/epg.xml
fi
cp -f /media/hdd/epg.xml /tmp/epg.xml 2>/dev/null
get "$REPO/morafbi.sources.xml" /etc/epgimport/morafbi.sources.xml
get "$REPO/morafbi.channels.xml" /etc/epgimport/morafbi.channels.xml
ls -lh /media/hdd/epg.xml /etc/epgimport/morafbi.* 2>/dev/null
cat > /usr/bin/morafbi-epg-update.sh << 'EOF'
#!/bin/sh
REPO="https://raw.githubusercontent.com/morafbi/poland-guide/main"
if command -v curl >/dev/null 2>&1; then
  curl -kL -o /tmp/epg.xml.gz "$REPO/epg.xml.gz" 2>/dev/null && gunzip -c /tmp/epg.xml.gz > /media/hdd/epg.xml 2>/dev/null || curl -kL -o /media/hdd/epg.xml "$REPO/epg.xml" 2>/dev/null
else
  wget -O /tmp/epg.xml.gz "$REPO/epg.xml.gz" 2>/dev/null && gunzip -c /tmp/epg.xml.gz > /media/hdd/epg.xml 2>/dev/null || wget -O /media/hdd/epg.xml "$REPO/epg.xml" 2>/dev/null
fi
cp -f /media/hdd/epg.xml /tmp/epg.xml 2>/dev/null
EOF
chmod +x /usr/bin/morafbi-epg-update.sh
mkdir -p /etc/cron/crontabs
touch /etc/cron/crontabs/root
grep -q morafbi-epg-update /etc/cron/crontabs/root 2>/dev/null || echo "10 5 * * * /usr/bin/morafbi-epg-update.sh" >> /etc/cron/crontabs/root
killall -HUP crond 2>/dev/null; true
echo "[morafbi] DONE. EPGImport -> Morafbi -> Import"
