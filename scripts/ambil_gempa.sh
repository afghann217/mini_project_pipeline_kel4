#!/bin/bash
set -euo pipefail

BASE_DIR="/opt/mini_project_pipeline"
WEB_DATA_DIR="/var/www/html/portal_data"
TANGGAL=$(date +%F)
FOLDER_RAW="$BASE_DIR/data/raw/$TANGGAL"
FOLDER_CLEAN="$BASE_DIR/data/clean/$TANGGAL"
FILE_LOG="$BASE_DIR/logs/pipeline.log"

mkdir -p "$FOLDER_RAW" "$FOLDER_CLEAN" "$BASE_DIR/logs"

catat_log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$FILE_LOG"
}

catat_log "Memulai pipeline pengolahan data gempa."

# 1. Mengunduh data mentah BMKG
curl -fLSs "https://data.bmkg.go.id/DataMKG/TEWS/gempadirasakan.json" -o "$FOLDER_RAW/gempa.json"
catat_log "Data JSON berhasil diambil dari BMKG."

# 2. Validasi JSON
jq -e '.Infogempa.gempa | type == "array" and length > 0' "$FOLDER_RAW/gempa.json" > /dev/null
catat_log "Validasi data JSON berhasil."

# 3. Konversi JSON ke CSV (8 kolom lengkap)
{
    echo '"Tanggal","Jam","DateTime","Coordinates","Magnitude","Kedalaman","Wilayah","Dirasakan"'
    jq -r '.Infogempa.gempa[] | [
        .Tanggal,
        .Jam,
        .DateTime,
        .Coordinates,
        .Magnitude,
        .Kedalaman,
        .Wilayah,
        .Dirasakan
    ] | @csv' "$FOLDER_RAW/gempa.json"
} > "$FOLDER_CLEAN/gempa.csv"
catat_log "Data JSON berhasil diubah menjadi CSV."

# 4. Hitung statistik
JUMLAH=$(jq '.Infogempa.gempa | length' "$FOLDER_RAW/gempa.json")
MAGNITUDO_TERBESAR=$(jq -r '[.Infogempa.gempa[].Magnitude | tonumber] | max' "$FOLDER_RAW/gempa.json")
RATA_RATA=$(jq -r '[.Infogempa.gempa[].Magnitude | tonumber] | add / length' "$FOLDER_RAW/gempa.json" | awk '{printf "%.2f", $1}')

# 5. Simpan ringkasan
{
    echo "RINGKASAN DATA GEMPA BMKG"
    echo "Tanggal pengambilan: $(date +%d-%m-%Y)"
    echo "Jumlah kejadian gempa: $JUMLAH"
    echo "Magnitudo terbesar: $MAGNITUDO_TERBESAR"
    echo "Rata-rata magnitudo: $RATA_RATA"
} > "$FOLDER_CLEAN/ringkasan.txt"

# 6. Olah access log Apache
FILE_APACHE="/var/log/apache2/portal_data_access.log"
if [[ -f "$FILE_APACHE" ]]; then
    cp "$FILE_APACHE" "$FOLDER_RAW/apache_access.log"
    awk '{jumlah[$9]++} END {
        for (status in jumlah)
            print "HTTP", status, ":", jumlah[status], "akses"
    }' "$FILE_APACHE" | sort > "$FOLDER_CLEAN/ringkasan_apache.txt"
    catat_log "Access log Apache berhasil diolah."
fi

# 7. Salin output terbaru ke direktori web dashboard Apache
cp "$FOLDER_CLEAN/gempa.csv" "$WEB_DATA_DIR/latest_clean.csv"
cp "$FOLDER_CLEAN/ringkasan.txt" "$WEB_DATA_DIR/latest_summary.txt"
chmod 644 "$WEB_DATA_DIR/latest_clean.csv" "$WEB_DATA_DIR/latest_summary.txt"

catat_log "Pipeline selesai. Jumlah gempa: $JUMLAH. Dashboard diperbarui."
