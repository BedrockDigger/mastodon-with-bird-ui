#!/bin/bash
# Mastodon Bird UI - Locale Enrichment for Mastodon Themes
#
# Enriches config/locales/*.yml across all Mastodon-supported languages after
# upstream ronilaukkarinen/mastodon-bird-ui's install-to-mastodon.sh has run.
#
# It is idempotent and safe to run multiple times:
#   - Ensures a `themes:` block exists in every base locale file
#   - Scopes all reads, edits, and deletions strictly under `^  themes:`
#   - Preserves native brand names (e.g. ماستدون, ماستودون, מסטودון) under `mastodon-dark`
#   - Preserves existing upstream labels (e.g. en.yml / fi.yml)
#   - Adds localized labels for accessible theme variations across 106 languages
#
# Usage: bash scripts/localize-themes.sh --path /opt/mastodon [--default | --no-default] [--variations | --no-variations]

set -euo pipefail

MASTODON_PATH="${MASTODON_PATH:-}"
SET_DEFAULT="${SET_DEFAULT:-y}"
ADD_VARIATIONS="${ADD_VARIATIONS:-y}"

usage() {
  cat << EOF
Usage: bash $0 -p|--path <mastodon_dir> [-d|--default | --no-default] [-v|--variations | --no-variations]

Options:
  -p, --path            Path to Mastodon installation (required)
  -d, --default         Bird UI is set as the server default theme (default)
      --no-default      Stock Mastodon is set as the server default theme
  -v, --variations      Include accessible theme variations (default)
      --no-variations   Remove accessible theme variation locale entries
  -h, --help            Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -p|--path)
      if [[ $# -lt 2 ]]; then
        echo "Error: $1 requires a path argument" >&2
        exit 1
      fi
      MASTODON_PATH="$2"
      shift 2
      ;;
    -d|--default)
      SET_DEFAULT="y"
      shift
      ;;
    --no-default)
      SET_DEFAULT="n"
      shift
      ;;
    -v|--variations)
      ADD_VARIATIONS="y"
      shift
      ;;
    --no-variations)
      ADD_VARIATIONS="n"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [ -z "$MASTODON_PATH" ]; then
  echo "Error: --path is required" >&2
  usage >&2
  exit 1
fi

LOCALES_DIR="$MASTODON_PATH/config/locales"
if [ ! -d "$LOCALES_DIR" ]; then
  echo "Error: Locales directory not found: $LOCALES_DIR" >&2
  exit 1
fi

# Lookup table for "Accessible" and "Accessible Plus" across all 106 Mastodon supported languages
get_accessible_labels() {
  local lang="$1"
  case "$lang" in
    af) echo "Toeganklik|Toeganklik Plus" ;;
    an) echo "Accesible|Accesible Plus" ;;
    ar) echo "إمكانية الوصول|إمكانية الوصول بلس" ;;
    ast) echo "Accesible|Accesible Plus" ;;
    az) echo "Əlçatan|Əlçatan Plus" ;;
    be) echo "Даступны|Даступны Плюс" ;;
    bg) echo "Достъпен|Достъпен Плюс" ;;
    bn) echo "অভিগম্য|অভিগম্য প্লাস" ;;
    br) echo "Monedus|Monedus Plus" ;;
    bs) echo "Pristupačno|Pristupačno Plus" ;;
    ca) echo "Accessible|Accessible Plus" ;;
    ckb) echo "دەستپێگەیشتوو|دەستپێگەیشتوو پڵەس" ;;
    co) echo "Accessibile|Accessibile Plus" ;;
    cs) echo "Přístupný|Přístupný Plus" ;;
    cy) echo "Hygyrch|Hygyrch Plus" ;;
    da) echo "Tilgængelig|Tilgængelig Plus" ;;
    de) echo "Barrierefrei|Barrierefrei Plus" ;;
    el) echo "Προσβάσιμο|Προσβάσιμο Plus" ;;
    en|en-GB) echo "Accessible|Accessible Plus" ;;
    eo) echo "Alirebla|Alirebla Plus" ;;
    es|es-AR|es-MX) echo "Accesible|Accesible Plus" ;;
    et) echo "Juurdepääsetav|Juurdepääsetav Plus" ;;
    eu) echo "Erabilerraza|Erabilerraza Plus" ;;
    fa) echo "دسترس‌پذیر|دسترس‌پذیر پلاس" ;;
    fi) echo "saavutettava|saavutettava Plus" ;;
    fil) echo "Maa-access|Maa-access Plus" ;;
    fo) echo "Atkomiligt|Atkomiligt Plus" ;;
    fr|fr-CA) echo "Accessible|Accessible Plus" ;;
    fy) echo "Tagonklik|Tagonklik Plus" ;;
    ga) echo "Inrochtana|Inrochtana Plus" ;;
    gd) echo "So-ruigsinneach|So-ruigsinneach Plus" ;;
    gl) echo "Accesible|Accesible Plus" ;;
    he) echo "נגיש|נגיש פלוס" ;;
    hi) echo "सुगम|सुगम प्लस" ;;
    hr) echo "Pristupačno|Pristupačno Plus" ;;
    hu) echo "Akadálymentes|Akadálymentes Plus" ;;
    hy) echo "Մատչելի|Մատչելի Պլյուս" ;;
    ia) echo "Accessibile|Accessibile Plus" ;;
    id) echo "Aksesibel|Aksesibel Plus" ;;
    ie) echo "Accessibil|Accessibil Plus" ;;
    ig) echo "Enwere ike ịnweta|Enwere ike ịnweta Plus" ;;
    io) echo "Acesebla|Acesebla Plus" ;;
    is) echo "Aðgengilegt|Aðgengilegt Plus" ;;
    it) echo "Accessibile|Accessibile Plus" ;;
    ja) echo "アクセシブル|アクセシブル Plus" ;;
    ka) echo "ხელმისაწვდომი|ხელმისაწვდომი პლუსი" ;;
    kab) echo "Ufay|Ufay Plus" ;;
    kk) echo "Қолжетімді|Қолжетімді Плюс" ;;
    kn) echo "ಲಭ್ಯ|ಲಭ್ಯ ಪ್ಲಸ್" ;;
    ko) echo "접근성|접근성 Plus" ;;
    ku) echo "Gihîştinbar|Gihîştinbar Plus" ;;
    kw) echo "Hedhadow|Hedhadow Plus" ;;
    la) echo "Accessibilis|Accessibilis Plus" ;;
    lad) echo "Aksisivle|Aksisivle Plus" ;;
    lt) echo "Pritaikyta|Pritaikyta Plus" ;;
    lv) echo "Pieejams|Pieejams Plus" ;;
    mk) echo "Пристапно|Пристапно Плус" ;;
    ml) echo "ആക്സസിബിൾ|ആക്സസിബിൾ പ്ലസ്" ;;
    mr) echo "प्रवेशयोग्य|प्रवेशयोग्य प्लस" ;;
    ms) echo "Boleh Diakses|Boleh Diakses Plus" ;;
    my) echo "အသုံးပြုနိုင်မှု|အသုံးပြုနိုင်မှု Plus" ;;
    nan-TW) echo "無障礙|無障礙 Plus" ;;
    ne) echo "पहुँचयोग्य|पहुँचयोग्य प्लस" ;;
    nl) echo "Toegankelijk|Toegankelijk Plus" ;;
    nn) echo "Tilgjengeleg|Tilgjengeleg Plus" ;;
    no) echo "Tilgjengelig|Tilgjengelig Plus" ;;
    oc) echo "Accessible|Accessible Plus" ;;
    pa) echo "ਪਹੁੰਚਯੋਗ|ਪਹੁੰਚਯੋਗ ਪਲੱਸ" ;;
    pl) echo "Dostępny|Dostępny Plus" ;;
    pt-BR|pt-PT) echo "Acessível|Acessível Plus" ;;
    ro) echo "Accesibil|Accesibil Plus" ;;
    ru) echo "Специальные возможности|Специальные возможности Плюс" ;;
    ry) echo "Доступный|Доступный Плус" ;;
    sa) echo "सुलभः|सुलभः प्लस" ;;
    sc) echo "Accessìbile|Accessìbile Plus" ;;
    sco) echo "Accessible|Accessible Plus" ;;
    si) echo "ප්‍රවේශ විය හැකි|ප්‍රවේශ විය හැකි Plus" ;;
    sk) echo "Prístupný|Prístupný Plus" ;;
    sl) echo "Dostopno|Dostopno Plus" ;;
    sq) echo "I kapshëm|I kapshëm Plus" ;;
    sr) echo "Приступачно|Приступачно Плус" ;;
    sr-Latn) echo "Pristupačno|Pristupačno Plus" ;;
    sv) echo "Tillgänglig|Tillgänglig Plus" ;;
    szl) echo "Dostympny|Dostympny Plus" ;;
    ta) echo "அணுகக்கூடியது|அணுகக்கூடியது பிளஸ்" ;;
    tai) echo "Accessible|Accessible Plus" ;;
    te) echo "అందుబాటు|అందుబాటు ప్లస్" ;;
    th) echo "การเข้าถึง|การเข้าถึง Plus" ;;
    tlh) echo "ghoSpu'bogh|ghoSpu'bogh Plus" ;;
    tok) echo "pona tawa jan|pona tawa jan sin" ;;
    tr) echo "Erişilebilir|Erişilebilir Plus" ;;
    tt) echo "Уңайлы|Уңайлы Плюс" ;;
    ug) echo "قولايلىق|قولايلىق پىليۇس" ;;
    uk) echo "Доступна|Доступна Плюс" ;;
    ur) echo "قابل رسائی|قابل رسائی پلس" ;;
    uz) echo "Qulay|Qulay Plus" ;;
    vi) echo "Tiếp cận|Tiếp cận Plus" ;;
    zgh) echo "Accessible|Accessible Plus" ;;
    zh-CN) echo "无障碍|无障碍 Plus" ;;
    zh-HK|zh-TW) echo "無障礙|無障礙 Plus" ;;
    *) echo "Accessible|Accessible Plus" ;;
  esac
}

ensure_themes_section() {
  local file="$1"
  [ ! -f "$file" ] && return 0

  if ! grep -q "^  themes:" "$file"; then
    awk '
      /^['\''"]?[a-zA-Z0-9_-]+['\''"]?:/ && !done {
        print
        print "  themes:"
        print "    default: Mastodon"
        done = 1
        next
      }
      { print }
    ' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
  fi
}

has_theme_key() {
  local file="$1"
  local key="$2"

  [ ! -f "$file" ] && return 1
  LOCALE_PREFIX="    ${key}:" awk '
    BEGIN { in_themes = 0; found = 0; prefix = ENVIRON["LOCALE_PREFIX"] }
    /^  themes:/ { in_themes = 1; next }
    in_themes && /^  [^ ]/ { in_themes = 0 }
    in_themes && index($0, prefix) == 1 { found = 1; exit }
    END { exit !found }
  ' "$file"
}

get_theme_value() {
  local file="$1"
  local key="$2"

  [ ! -f "$file" ] && return 0
  LOCALE_PREFIX="    ${key}:" awk '
    BEGIN { in_themes = 0; prefix = ENVIRON["LOCALE_PREFIX"] }
    /^  themes:/ { in_themes = 1; next }
    in_themes && /^  [^ ]/ { in_themes = 0 }
    in_themes && index($0, prefix) == 1 {
      val = substr($0, length(prefix) + 1)
      sub(/^[ \t]+/, "", val)
      sub(/[ \t]+$/, "", val)
      print val
      exit
    }
  ' "$file" | tr -d '\042\047'
}

remove_theme_key() {
  local file="$1"
  local key="$2"

  [ ! -f "$file" ] && return 0
  if has_theme_key "$file" "$key"; then
    LOCALE_PREFIX="    ${key}:" awk '
      BEGIN { in_themes = 0; prefix = ENVIRON["LOCALE_PREFIX"] }
      /^  themes:/ { in_themes = 1; print; next }
      in_themes && /^  [^ ]/ { in_themes = 0 }
      in_themes && index($0, prefix) == 1 { next }
      { print }
    ' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
  fi
}

add_theme_key() {
  local file="$1"
  local key="$2"
  local value="$3"

  [ ! -f "$file" ] && return 0
  if ! has_theme_key "$file" "$key" && grep -q "^  themes:" "$file"; then
    LOCALE_KEY="$key" LOCALE_VAL="$value" awk '
      BEGIN { done = 0; k = ENVIRON["LOCALE_KEY"]; v = ENVIRON["LOCALE_VAL"] }
      /^  themes:/ && !done {
        print
        print "    " k ": " v
        done = 1
        next
      }
      { print }
    ' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
  fi
}

set_theme_default() {
  local file="$1"
  local value="$2"

  [ ! -f "$file" ] && return 0
  if has_theme_key "$file" "default"; then
    LOCALE_VAL="$value" awk '
      BEGIN { in_themes = 0; v = ENVIRON["LOCALE_VAL"] }
      /^  themes:/ { in_themes = 1; print; next }
      in_themes && /^  [^ ]/ { in_themes = 0 }
      in_themes && index($0, "    default:") == 1 {
        print "    default: " v
        next
      }
      { print }
    ' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
  else
    add_theme_key "$file" "default" "$value"
  fi
}

STALE_THEME_KEYS="mastodon-light contrast system mastodon-bird-ui-dark mastodon-bird-ui-light mastodon-bird-ui-contrast mastodon-bird-ui-dark-change-to-stars hide-finnish hide-finnish-change-to-stars hide-translate-links mastodon-bird-ui-light-hide-finnish mastodon-bird-ui-light-hide-finnish-change-to-stars mastodon-bird-ui-light-hide-translate-links mastodon-bird-ui-accessible-hide-finnish"

processed_count=0

for locale_file in "$LOCALES_DIR"/*.yml; do
  [ ! -f "$locale_file" ] && continue
  filename=$(basename "$locale_file")

  # Skip component-specific locale files
  case "$filename" in
    activerecord.*|devise.*|doorkeeper.*|simple_form.*)
      continue
      ;;
  esac

  base_lang="${filename%.yml}"

  ensure_themes_section "$locale_file"

  for stale_key in $STALE_THEME_KEYS; do
    remove_theme_key "$locale_file" "$stale_key"
  done

  if [[ "$SET_DEFAULT" =~ ^[Yy]$ ]]; then
    remove_theme_key "$locale_file" "mastodon-bird-ui-auto"

    orig_name=$(get_theme_value "$locale_file" "default")
    if [ -z "$orig_name" ] || [ "$orig_name" = "Mastodon Bird UI" ]; then
      existing_dark=$(get_theme_value "$locale_file" "mastodon-dark")
      orig_name="${existing_dark:-Mastodon}"
    fi

    set_theme_default "$locale_file" "Mastodon Bird UI"
    add_theme_key "$locale_file" "mastodon-dark" "$orig_name"
  else
    remove_theme_key "$locale_file" "mastodon-dark"

    current_default=$(get_theme_value "$locale_file" "default")
    if [ "$current_default" = "Mastodon Bird UI" ]; then
      set_theme_default "$locale_file" "Mastodon"
    fi

    add_theme_key "$locale_file" "mastodon-bird-ui-auto" "Mastodon Bird UI"
  fi

  if [[ "$ADD_VARIATIONS" =~ ^[Yy]$ ]]; then
    IFS="|" read -r acc_label acc_plus_label <<< "$(get_accessible_labels "$base_lang")"
    add_theme_key "$locale_file" "mastodon-bird-ui-accessible" "Mastodon Bird UI ($acc_label)"
    add_theme_key "$locale_file" "mastodon-bird-ui-accessible-plus" "Mastodon Bird UI ($acc_plus_label)"
  else
    remove_theme_key "$locale_file" "mastodon-bird-ui-accessible"
    remove_theme_key "$locale_file" "mastodon-bird-ui-accessible-plus"
  fi

  processed_count=$((processed_count + 1))
done

echo "Localized theme entries across $processed_count base locale files."
