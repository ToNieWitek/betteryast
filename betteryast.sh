#!/bin/bash
# ==============================================================================
# betteryast.sh - Terminalowy menedżer usług dla openSUSE Leap 16.0
# ==============================================================================

# --- ZABEZPIECZENIA I SPRAWDZANIE SYSTEMU ---
if [[ $EUID -ne 0 ]]; then
    echo "Błąd: Ten skrypt musi zostać uruchomiony z uprawnieniami roota (root)!"
    echo "Użyj: sudo $0"
    exit 1
fi

if [[ -f /etc/os-release ]]; then
    source /etc/os-release
    if [[ "$ID" != "opensuse-leap" || "$VERSION_ID" != "16.0" ]]; then
        echo "Błąd: Ten skrypt został zaprojektowany WYŁĄCZNIE dla openSUSE Leap 16.0!"
        echo "Twój system to: $PRETTY_NAME"
        exit 1
    fi
else
    echo "Błąd: Nie można zweryfikować systemu (brak /etc/os-release)."
    exit 1
fi

# --- STAŁE I KONFIGURACJA ---
APP_LANG="PL"
CONF_NAMED="/etc/named.conf"
DIR_NAMED_MASTER="/var/lib/named/master"
CONF_DHCPD="/etc/dhcpd.conf"
CONF_DHCPD_SYS="/etc/sysconfig/dhcpd"
CONF_SMB="/etc/samba/smb.conf"
CONF_FTP="/etc/vsftpd.conf"

# Stałe kolorów dla dialog
C_RES="\Z0"
C_ERR="\Z1"
C_OK="\Z2"
C_WARN="\Z3"
C_INFO="\Z4"

# --- SILNIK UI (FUNKCJE POMOCNICZE) ---
ui_msg() { dialog --colors --title "$1" --msgbox "$2" 12 70; }
ui_text() { dialog --colors --title "$1" --textbox "$2" 22 80; }
ui_yesno() { dialog --colors --title "$1" --yesno "$2" 8 60; }
ui_input() { dialog --colors --title "$1" --inputbox "$2" 8 60 "$3" 3>&1 1>&2 2>&3; }
ui_infobox() { dialog --colors --infobox "$1" 4 60; }
ui_menu() {
    local title="$1"
    local text="$2"
    shift 2
    dialog --colors --title "$title" --cancel-label "$BTN_CANCEL" --ok-label "$BTN_OK" --menu "$text" 22 85 15 "$@" 3>&1 1>&2 2>&3
}

# --- SYSTEM JĘZYKOWY ---
set_lang() {
    if [[ "$APP_LANG" == "PL" ]]; then
        M_TITLE="BetterYaST - Menedżer Systemu"
        M_MENU_TITLE="Główne Menu"
        M_OP_SAMBA="Samba"
        M_OP_DNS="DNS (Bind)"
        M_OP_DHCP="DHCP"
        M_OP_FW="Firewall"
        M_OP_FTP="FTP (vsftpd)"
        M_OP_LANG="Zmień język (PL -> EN)"
        M_EXIT="Wyjście"
        M_WIP="Funkcja w budowie..."
        BTN_OK="Wybierz"; BTN_CANCEL="Wstecz"; BTN_YES="Tak"; BTN_NO="Nie"
        
        L_STATUS="Status"; L_STATS="Statystyki"; L_DASH="Dashboard"
        D_MANAGE="Wejdź w zarządzanie"; D_RESTART="Restartuj usługę"
        D_START="Uruchom (Start)"; D_STOP="Zatrzymaj (Stop)"
        D_ENABLE="Włącz Autostart (Enable)"; D_DISABLE="Wyłącz Autostart (Disable)"
        D_ZONE="Zmień strefę do edycji"
        
        DNS_M_TITLE="Zarządzanie DNS"; DNS_M_ADD="+ Dodaj nową strefę"; DNS_M_GLOBAL="* Ustawienia globalne"; DNS_M_CHECK="* Sprawdź konfigurację"
        DNS_ADD_TYPE="Wybierz typ strefy (do przodu / do tyłu):"; DNS_ADD_FWD="Wyszukiwanie do przodu"; DNS_ADD_REV="Wyszukiwanie do tyłu"
        DNS_ADD_NAME="Podaj nazwę strefy (np. domena.local):"; DNS_REC_ADD="+ Dodaj nowy rekord"; DNS_REC_TITLE="Rekordy dla: "
        DNS_Z_TITLE="Opcje Strefy: "; DNS_Z_RECORDS="Lista rekordów"; DNS_Z_EDIT="Edytuj plik strefy ręcznie"; DNS_Z_DEL="Usuń strefę całkowicie"
        DNS_S_COUNT=" - Liczba skonfigurowanych stref: "
        DNS_L_REC_N="Nazwa rekordu (np. www, @ lub oktet):"; DNS_L_REC_T="Typ rekordu:"; DNS_L_REC_V="Wartość (np. IP):"
        DNS_ERR_FILE="Błąd: Brak pliku strefy."; DNS_ASK_DEL="Usunąć rekord (linia %s)?"
        DNS_L_SOA="SOA: Podaj główną domenę (np. domena.local):"; DNS_ASK_ADD_REC="Strefa utworzona. Dodać rekord?"
        DNS_L_FWD="Forwarders: Podaj adresy IP (np. 8.8.8.8;):"; DNS_L_AQ="Allow-Query: Dozwolone sieci (np. any;):"
        DNS_M_V4="Przełączono na IPv4 Only."; DNS_M_V6="Włączono IPv6."; DNS_M_REC_OK="Rekord został dodany."
        
        DHCP_M_TITLE="Zarządzanie DHCP"; DHCP_M_ADD="+ Dodaj zakres (Subnet)"; DHCP_M_GLOBAL="* Ustawienia globalne"; DHCP_M_CHECK="* Sprawdź konfigurację"
        DHCP_S_OPTS="Zarządzaj opcjami (Routers, DNS, etc.)"; DHCP_S_RESV="Zarządzaj rezerwacjami (Hosty)"
        DHCP_S_COUNT=" - Liczba aktywnych zakresów (subnets): "
        DHCP_L_SUB="IP podsieci (np. 192.168.1.0):"; DHCP_L_MASK="Maska (np. 255.255.255.0):"
        DHCP_L_R1="Początek puli:"; DHCP_L_R2="Koniec puli:"
        DHCP_L_IF="Interfejsy DHCP: Wybierz karty sieciowe:"
        DHCP_L_DLT="Default Lease Time:"; DHCP_L_MLT="Max Lease Time:"
        DHCP_L_OPT_N="Nazwa opcji (np. routers):"; DHCP_L_OPT_V="Wartość opcji:"
        DHCP_L_H_N="Nazwa hosta:"; DHCP_L_H_M="Adres MAC:"; DHCP_L_H_I="Stały adres IP:"
        DHCP_ASK_DEL_SUB="Na pewno usunąć cały zakres %s?"
        DHCP_L_SUB_MAN="Opcje zakresu: %s"; DHCP_ASK_DEL_R="Usunąć rezerwację (linia %s)?"
        
        SMB_M_TITLE="Zarządzanie Samba"; SMB_M_ADD="+ Dodaj udział"; SMB_M_USERS="* Użytkownicy"; SMB_M_GLOBAL="* Ustawienia globalne"; SMB_M_CHECK="* Sprawdź konfigurację"
        SMB_S_OPTS="Lista opcji udziału (Dodaj/Usuń parametry)"; SMB_M_SHARES="* Zarządzaj Udziałami"
        SMB_S_COUNT=" - Liczba udziałów sieciowych: "
        SMB_L_U_ADD="+ Dodaj nowego użytkownika"; SMB_L_U_MAN="Zarządzaj użytkownikiem"
        SMB_L_U_NEW="Nowy użytkownik: Nazwa logowania:"; SMB_L_U_SYS="Użytkownik systemowy '%s' nie istnieje. Utworzyć?"
        SMB_L_U_ERR_SYS="Błąd: Użytkownik musi istnieć w systemie."; SMB_L_U_PASS="Hasło:"; SMB_L_U_CONF="Potwierdź hasło:"
        SMB_L_U_MISM="Błąd: Hasła się nie zgadzają!"; SMB_L_U_OK="Użytkownik dodany!"; SMB_L_U_FAIL="Błąd podczas dodawania."
        SMB_L_U_ACT="Akcja dla %s:"; SMB_L_U_PCH="Zmień hasło"; SMB_L_U_DEL="Usuń z Samby"
        SMB_L_U_ASK_DEL="Na pewno usunąć '%s' z bazy Samby?"; SMB_L_U_DEL_OK="Konto Samba skasowane."
        SMB_L_G_WG="Workgroup (np. WORKGROUP):"; SMB_L_G_DESC="Opis serwera:"; SMB_L_G_IF="Interfejsy (np. eth0 192.168.1.0/24):"
        SMB_L_S_N="Nazwa udziału (np. Dane):"; SMB_L_S_P="Ścieżka (np. /srv/samba/doc):"
        SMB_L_S_B="Widoczność: Czy udział ma być widoczny?"; SMB_L_S_RO="Dostęp: Tylko do odczytu?"
        SMB_L_S_G="Goście: Zezwalać na dostęp bez hasła?"; SMB_L_S_DIR="Katalog '%s' nie istnieje. Utworzyć?"
        SMB_L_S_OK="Udział [%s] został dodany!"; SMB_L_S_NOT="Błąd: Nie znaleziono udziału."
        SMB_L_S_PAR="Parametr (np. create mask):"; SMB_L_S_VAL="Wartość (np. 0660):"
        SMB_ASK_DEL_P="Usunąć ten parametr?"
        SMB_L_S_MAN="Zarządzaj Udziałem: [%s]"
        
        FW_M_TITLE="Zarządzanie Firewall"; FW_M_GLOBAL="* Ustawienia globalne"; FW_M_ADD="+ Dodaj nową zasadę"
        FW_S_DEF=" - Domyślna strefa: "; FW_S_OFF=" - Firewall nieaktywny."
        FW_M_SVC="Zarządzanie Usługami (Services)"; FW_M_PRT="Zarządzanie Portami (Ports)"; FW_M_RCH="Zaawansowane Reguły (Rich Rules)"
        FW_L_ACTIVE="[AKTYWNE]"; FW_L_TOGGLE="Zmień Zezwól/Zablokuj (Rich-rules)"; FW_L_DEL="Usuń bezpowrotnie"
        FW_L_ADD_MSG="Wpisz wartość (np. http, 80/tcp, lub rich-rule):"
        FW_L_G_MASQ="Przełącz Masquerade (Obecnie: %s)"; FW_L_G_PANIC="Przełącz Tryb Paniki (Obecnie: %s)"; FW_L_G_DEF="Zmień domyślną strefę"
        FW_TOGGLE="Firewall: Przełącz regułę dla usługi %s"
        
        FTP_M_TITLE="Zarządzanie FTP (vsftpd)"; FTP_M_ANON="Dostęp Anonimowy"; FTP_M_LOCAL="Użytkownicy i Prawa"; FTP_M_NET="Sieć i Tryb Pasywny"
        FTP_M_SEC="Bezpieczeństwo i SSL"; FTP_M_ADV="Zaawansowane i Limity"; FTP_S_ANON=" - Anonimowy dostęp: "; FTP_S_SSL=" - Szyfrowanie SSL: "
        FTP_L_ROOT="Ścieżka główna (local_root/anon_root):"; FTP_L_PORT="Port nasłuchiwania (domyślnie 21):"
        FTP_L_PASV_MIN="Port pasywny MIN:"; FTP_L_PASV_MAX="Port pasywny MAX:"
        FTP_L_BANNER="Banner powitalny:"; FTP_L_MAX_C="Maks. klientów:"; FTP_L_MAX_IP="Maks. połączeń z 1 IP:"
        FTP_M_CHECK="* Sprawdź konfigurację"; FTP_M_GLOBAL="* Ustawienia globalne"
        
        C_RESULT="Wynik weryfikacji"; C_OK_MSG="Konfiguracja wygląda na poprawną."
        S_RESTARTING="Restartowanie usługi..."; S_STARTING="Uruchamianie usługi..."; S_STOPPING="Zatrzymywanie usługi..."
        S_ENABLING="Włączanie autostartu..."; S_DISABLING="Wyłączanie autostartu..."
        PKG_INST="Instalacja"; PKG_ASK="Pakiet %s nie jest zainstalowany. Czy chcesz go zainstalować?"
        PKG_KILL="Zamykanie procesów PackageKit (odblokowanie zyppera)..."
        PKG_IN_ZYP="Instalowanie %s przez zypper..."
        
        L_YES_V="Tak (Widoczny)"; L_NO_H="Nie (Ukryty)"; L_RO_V="Tak (Tylko odczyt)"; L_RW_V="Nie (Zapis/Odczyt)"
        L_G_V="Tak (Dostęp gości)"; L_G_N="Nie (Wymaga konta)"; L_ON="Włączone"; L_OFF="Wyłączone"
    else
        M_TITLE="BetterYaST - System Manager"
        M_MENU_TITLE="Main Menu"
        M_OP_SAMBA="Samba"
        M_OP_DNS="DNS (Bind)"
        M_OP_DHCP="DHCP"
        M_OP_FW="Firewall"
        M_OP_FTP="FTP (vsftpd)"
        M_OP_LANG="Change Language (EN -> PL)"
        M_EXIT="Exit"
        M_WIP="Work In Progress..."
        BTN_OK="Select"; BTN_CANCEL="Back"; BTN_YES="Yes"; BTN_NO="No"
        
        L_STATUS="Status"; L_STATS="Statistics"; L_DASH="Dashboard"
        D_MANAGE="Manage Service"; D_RESTART="Restart Service"
        D_START="Start Service"; D_STOP="Stop Service"
        D_ENABLE="Enable Autostart"; D_DISABLE="Disable Autostart"
        D_ZONE="Change Zone to Edit"
        
        DNS_M_TITLE="DNS Management"; DNS_M_ADD="+ Add new zone"; DNS_M_GLOBAL="* Global settings"; DNS_M_CHECK="* Check config"
        DNS_ADD_TYPE="Choose zone type:"; DNS_ADD_FWD="Forward Zone"; DNS_ADD_REV="Reverse Zone"
        DNS_ADD_NAME="Enter zone name:"; DNS_REC_ADD="+ Add new record"; DNS_REC_TITLE="Records for: "
        DNS_Z_TITLE="Zone Options: "; DNS_Z_RECORDS="Record list"; DNS_Z_EDIT="Edit zone file manually"; DNS_Z_DEL="Delete zone completely"
        DNS_S_COUNT=" - Configured zones count: "
        DNS_L_REC_N="Record name (e.g. www, @ or octet):"; DNS_L_REC_T="Record type:"; DNS_L_REC_V="Value (e.g. IP):"
        DNS_ERR_FILE="Error: Zone file not found."; DNS_ASK_DEL="Delete record (line %s)?"
        DNS_L_SOA="SOA: Enter main domain (e.g. domain.local):"; DNS_ASK_ADD_REC="Zone created. Add a record?"
        DNS_L_FWD="Forwarders: Enter IP addresses (e.g. 8.8.8.8;):"; DNS_L_AQ="Allow-Query: Allowed networks (e.g. any;):"
        DNS_M_V4="Switched to IPv4 Only."; DNS_M_V6="Enabled IPv6."; DNS_M_REC_OK="Record added."
        
        DHCP_M_TITLE="DHCP Management"; DHCP_M_ADD="+ Add subnet"; DHCP_M_GLOBAL="* Global settings"; DHCP_M_CHECK="* Check config"
        DHCP_S_OPTS="Manage options (Routers, DNS, etc.)"; DHCP_S_RESV="Manage reservations (Hosts)"
        DHCP_S_COUNT=" - Active subnets count: "
        DHCP_L_SUB="Subnet IP (e.g. 192.168.1.0):"; DHCP_L_MASK="Mask (e.g. 255.255.255.0):"
        DHCP_L_R1="Range Start:"; DHCP_L_R2="Range End:"
        DHCP_L_IF="DHCP Interfaces: Select network cards:"
        DHCP_L_DLT="Default Lease Time:"; DHCP_L_MLT="Max Lease Time:"
        DHCP_L_OPT_N="Option name (e.g. routers):"; DHCP_L_OPT_V="Option value:"
        DHCP_L_H_N="Host name:"; DHCP_L_H_M="MAC Address:"; DHCP_L_H_I="Fixed IP Address:"
        DHCP_ASK_DEL_SUB="Are you sure you want to delete subnet %s?"
        DHCP_L_SUB_MAN="Subnet Options: %s"; DHCP_ASK_DEL_R="Delete reservation (line %s)?"
        
        SMB_M_TITLE="Samba Management"; SMB_M_ADD="+ Add share"; SMB_M_USERS="* Users"; SMB_M_GLOBAL="* Global settings"; SMB_M_CHECK="* Check config"
        SMB_S_OPTS="Share options list"; SMB_M_SHARES="* Manage Shares"
        SMB_S_COUNT=" - Network shares count: "
        SMB_L_U_ADD="+ Add new user"; SMB_L_U_MAN="Manage user"
        SMB_L_U_NEW="New user: Login name:"; SMB_L_U_SYS="System user '%s' does not exist. Create now?"
        SMB_L_U_ERR_SYS="Error: User must exist in system."; SMB_L_U_PASS="Password:"; SMB_L_U_CONF="Confirm password:"
        SMB_L_U_MISM="Error: Passwords do not match!"; SMB_L_U_OK="User added!"; SMB_L_U_FAIL="Error adding user."
        SMB_L_U_ACT="Action for %s:"; SMB_L_U_PCH="Change password"; SMB_L_U_DEL="Remove from Samba"
        SMB_L_U_ASK_DEL="Delete '%s' from Samba database?"; SMB_L_U_DEL_OK="Samba account deleted."
        SMB_L_G_WG="Workgroup (e.g. WORKGROUP):"; SMB_L_G_DESC="Server string:"; SMB_L_G_IF="Interfaces (e.g. eth0 192.168.1.0/24):"
        SMB_L_S_N="Share name (e.g. Data):"; SMB_L_S_P="Path (e.g. /srv/samba/doc):"
        SMB_L_S_B="Visibility: Should share be visible?"; SMB_L_S_RO="Access: Read only?"
        SMB_L_S_G="Guests: Allow access without password?"; SMB_L_S_DIR="Directory '%s' does not exist. Create it?"
        SMB_L_S_OK="Share [%s] added!"; SMB_L_S_NOT="Error: Share not found."
        SMB_L_S_PAR="Parameter (e.g. create mask):"; SMB_L_S_VAL="Value (e.g. 0660):"
        SMB_ASK_DEL_P="Delete this parameter?"
        SMB_L_S_MAN="Manage Share: [%s]"
        
        FW_M_TITLE="Firewall Management"; FW_M_GLOBAL="* Global settings"; FW_M_ADD="+ Add new rule"
        FW_S_DEF=" - Default zone: "; FW_S_OFF=" - Firewall inactive."
        FW_M_SVC="Services Management"; FW_M_PRT="Ports Management"; FW_M_RCH="Advanced Rich Rules"
        FW_L_ACTIVE="[ACTIVE]"; FW_L_TOGGLE="Toggle Allow/Deny (Rich-rules)"; FW_L_DEL="Delete permanently"
        FW_L_ADD_MSG="Enter value (e.g. http, 80/tcp, or rich-rule):"
        FW_L_G_MASQ="Toggle Masquerade (Current: %s)"; FW_L_G_PANIC="Toggle Panic Mode (Current: %s)"; FW_L_G_DEF="Change default zone"
        FW_TOGGLE="Firewall: Toggle rule for service %s"
        
        FTP_M_TITLE="FTP Management (vsftpd)"; FTP_M_ANON="Anonymous Access"; FTP_M_LOCAL="Users and Permissions"; FTP_M_NET="Network and Passive Mode"
        FTP_M_SEC="Security and SSL"; FTP_M_ADV="Advanced and Limits"; FTP_S_ANON=" - Anonymous access: "; FTP_S_SSL=" - SSL Encryption: "
        FTP_L_ROOT="Root path (local_root/anon_root):"; FTP_L_PORT="Listen port (default 21):"
        FTP_L_PASV_MIN="Passive port MIN:"; FTP_L_PASV_MAX="Passive port MAX:"
        FTP_L_BANNER="Welcome banner:"; FTP_L_MAX_C="Max clients:"; FTP_L_MAX_IP="Max per IP:"
        FTP_M_CHECK="* Check config"; FTP_M_GLOBAL="* Global settings"
        
        C_RESULT="Verification Result"; C_OK_MSG="Configuration appears to be valid."
        S_RESTARTING="Restarting service..."; S_STARTING="Starting service..."; S_STOPPING="Stopping service..."
        S_ENABLING="Enabling autostart..."; S_DISABLING="Disabling autostart..."
        PKG_INST="Installation"; PKG_ASK="Package %s is not installed. Do you want to install it?"
        PKG_KILL="Killing PackageKit processes (unlocking zypper)..."
        PKG_IN_ZYP="Installing %s via zypper..."
        
        L_YES_V="Yes (Visible)"; L_NO_H="No (Hidden)"; L_RO_V="Yes (Read only)"; L_RW_V="No (Read/Write)"
        L_G_V="Yes (Guest access)"; L_G_N="No (Account required)"; L_ON="Enabled"; L_OFF="Disabled"
    fi
}

toggle_lang() {
    if [[ "$APP_LANG" == "PL" ]]; then APP_LANG="EN"; else APP_LANG="PL"; fi
    set_lang
}

set_lang

# --- SPRAWDZANIE ZALEŻNOŚCI ---
kill_packagekit() {
    ui_infobox "$PKG_KILL"
    systemctl stop packagekit 2>/dev/null
    killall -9 packagekitd 2>/dev/null
    rm -f /var/run/PackageKit/pid 2>/dev/null
    sleep 1
}

check_pkg() {
    local pkg="$1"
    if ! rpm -q "$pkg" &>/dev/null; then
        local msg=$(printf "$PKG_ASK" "$pkg")
        ui_yesno "$PKG_INST" "$msg"
        if [[ $? -eq 0 ]]; then
            kill_packagekit
            local in_msg=$(printf "$PKG_IN_ZYP" "$pkg")
            ui_infobox "$in_msg"
            zypper --non-interactive in "$pkg" >/dev/null 2>&1
            return $?
        fi
        return 1
    fi
    return 0
}

if ! command -v dialog &> /dev/null; then
    zypper --non-interactive in dialog >/dev/null 2>&1
fi

# --- FIREWALL UTILS ---
toggle_fw_service() {
    local svc="$1"
    if ! systemctl is-active --quiet firewalld; then
        ui_msg "Firewall" "$FW_S_OFF"
        return
    fi
    local zone=$(firewall-cmd --get-default-zone)
    if firewall-cmd --zone="$zone" --query-service="$svc" &>/dev/null; then
        firewall-cmd --permanent --zone="$zone" --remove-service="$svc"
    else
        firewall-cmd --permanent --zone="$zone" --add-service="$svc"
    fi
    firewall-cmd --reload >/dev/null
    ui_msg "Firewall" "$(printf "$FW_TOGGLE" "$svc")"
}

# --- DASHBOARD ENGINE ---
service_dashboard() {
    local unit="$1"
    local d_name="$2"
    local stats_cmd="$3"
    
    while true; do
        local status=$(systemctl is-active "$unit" 2>/dev/null)
        local is_enabled=$(systemctl is-enabled "$unit" 2>/dev/null)
        local status_color="$C_ERR"
        [[ "$status" == "active" ]] && status_color="$C_OK"
        
        local stats=$(eval "$stats_cmd")
        
        local choice=$(dialog --colors --title "$L_DASH: $d_name" \
            --cancel-label "$BTN_CANCEL" --ok-label "$BTN_OK" \
            --menu "$L_STATUS: $status_color$status$C_RES ($is_enabled)\n\n$L_STATS:\n$stats" 22 75 6 \
            "MANAGE" "$D_MANAGE" \
            "START" "$D_START" \
            "STOP" "$D_STOP" \
            "ENABLE" "$D_ENABLE" \
            "DISABLE" "$D_DISABLE" \
            "RESTART" "$D_RESTART" 3>&1 1>&2 2>&3)
            
        case "$choice" in
            "MANAGE") return 0 ;;
            "START") ui_infobox "$S_STARTING"; systemctl start "$unit" ;;
            "STOP") ui_infobox "$S_STOPPING"; systemctl stop "$unit" ;;
            "ENABLE") ui_infobox "$S_ENABLING"; systemctl enable --now "$unit" ;;
            "DISABLE") ui_infobox "$S_DISABLING"; systemctl disable --now "$unit" ;;
            "RESTART") 
                ui_infobox "$S_RESTARTING"
                systemctl restart "$unit" 2>/dev/null
                if [[ $? -ne 0 ]]; then
                    journalctl -u "$unit" -n 20 > /tmp/svc_err.txt
                    ui_text "$C_ERR: $d_name" /tmp/svc_err.txt
                fi ;;
            *) return 1 ;;
        esac
        sleep 1
    done
}

# --- STATYSTYKI USŁUG ---
dns_stats() {
    local count=$(grep "^zone " "$CONF_NAMED" 2>/dev/null | grep -v 'type hint' | awk -F'"' '{print $2}' | grep -v '^\.' | wc -l)
    echo "$DNS_S_COUNT$C_INFO$count$C_RES"
}
dhcp_stats() {
    local count=$(grep -c "^[ \t]*subnet " "$CONF_DHCPD" 2>/dev/null)
    echo "$DHCP_S_COUNT$C_INFO$count$C_RES"
}
smb_stats() {
    local count=$(grep -c "^[ \t]*\[" "$CONF_SMB" 2>/dev/null)
    [[ $count -gt 0 ]] && count=$((count - 1)) # minus [global]
    echo "$SMB_S_COUNT$C_INFO$count$C_RES"
}
fw_stats() {
    if systemctl is-active --quiet firewalld; then
        local def=$(firewall-cmd --get-default-zone 2>/dev/null)
        echo "$FW_S_DEF$C_INFO$def$C_RES"
    else
        echo "$FW_S_OFF"
    fi
}
ftp_stats() {
    local anon=$(grep "^anonymous_enable=" "$CONF_FTP" | cut -d'=' -f2)
    local ssl=$(grep "^ssl_enable=" "$CONF_FTP" | cut -d'=' -f2)
    echo "$FTP_S_ANON$C_INFO${anon:-NO}$C_RES"
    echo "$FTP_S_SSL$C_INFO${ssl:-NO}$C_RES"
}

# ==============================================================================
# MODUŁ FIREWALL (FIREWALLD)
# ==============================================================================

fw_manage_list() {
    local zone="$1"
    local type="$2" # service, port, rich-rule
    local title="$type ($zone)"
    
    while true; do
        local raw_list=""
        local items=()
        case "$type" in
            "service") raw_list=$(firewall-cmd --permanent --zone="$zone" --list-services); title="$FW_M_SVC ($zone)" ;;
            "port") raw_list=$(firewall-cmd --permanent --zone="$zone" --list-ports); title="$FW_M_PRT ($zone)" ;;
            "rich-rule") raw_list=$(firewall-cmd --permanent --zone="$zone" --list-rich-rules); title="$FW_M_RCH ($zone)" ;;
        esac
        
        items+=("ADD" "$FW_M_ADD")
        for item in $raw_list; do
            local color="$C_OK"
            [[ "$item" == *"reject"* || "$item" == *"drop"* ]] && color="$C_ERR"
            items+=("$item" "$color$FW_L_ACTIVE$C_RES")
        done
        
        local choice=$(ui_menu "$title" "$BTN_OK:" "${items[@]}")
        [[ -z "$choice" ]] && break
        
        if [[ "$choice" == "ADD" ]]; then
            local val=$(ui_input "$FW_M_ADD" "$FW_L_ADD_MSG")
            if [[ -n "$val" ]]; then
                firewall-cmd --permanent --zone="$zone" --add-$type="$val"
                firewall-cmd --reload
            fi
        else
            local r_act=$(ui_menu "$choice" "$BTN_OK:" "TOGGLE" "$FW_L_TOGGLE" "DEL" "$FW_L_DEL")
            case "$r_act" in
                "DEL")
                    ui_yesno "$FW_L_DEL" "$choice?"
                    if [[ $? -eq 0 ]]; then
                        firewall-cmd --permanent --zone="$zone" --remove-$type="$choice"
                        firewall-cmd --reload
                    fi ;;
                "TOGGLE")
                    if [[ "$type" == "rich-rule" ]]; then
                        local new_rule=""
                        if [[ "$choice" == *"reject"* ]]; then new_rule="${choice//reject/accept}"
                        elif [[ "$choice" == *"drop"* ]]; then new_rule="${choice//drop/accept}"
                        else new_rule="${choice//accept/reject}"; fi
                        firewall-cmd --permanent --zone="$zone" --remove-rich-rule="$choice"
                        firewall-cmd --permanent --zone="$zone" --add-rich-rule="$new_rule"
                        firewall-cmd --reload
                    else
                        ui_msg "INFO" "$FW_L_TOGGLE"
                    fi ;;
            esac
        fi
    done
}

fw_global_settings() {
    local zone="$1"
    while true; do
        local masq=$(firewall-cmd --zone="$zone" --query-masquerade)
        local panic=$(firewall-cmd --query-panic)
        local masq_msg=$(printf "$FW_L_G_MASQ" "$masq")
        local panic_msg=$(printf "$FW_L_G_PANIC" "$panic")
        
        local choice=$(ui_menu "$FW_M_GLOBAL: $zone" "$BTN_OK:" \
            "MASQ" "$masq_msg" \
            "PANIC" "$panic_msg" \
            "DEF" "$FW_L_G_DEF")
            
        case "$choice" in
            "MASQ")
                [[ "$masq" == "yes" ]] && firewall-cmd --permanent --zone="$zone" --remove-masquerade || firewall-cmd --permanent --zone="$zone" --add-masquerade
                firewall-cmd --reload ;;
            "PANIC")
                [[ "$panic" == "yes" ]] && firewall-cmd --panic-off || firewall-cmd --panic-on ;;
            "DEF")
                local zones=$(firewall-cmd --get-zones)
                local z_items=()
                for z in $zones; do z_items+=("$z" "Zone"); done
                local new_z=$(ui_menu "$FW_L_G_DEF" "$BTN_OK:" "${z_items[@]}")
                [[ -n "$new_z" ]] && firewall-cmd --set-default-zone="$new_z" ;;
            *) break ;;
        esac
    done
}

fw_menu() {
    check_pkg firewalld || return
    systemctl start firewalld && systemctl enable firewalld
    
    service_dashboard "firewalld" "$FW_M_TITLE" "fw_stats" || return
    
    local zone=$(firewall-cmd --get-default-zone)
    while true; do
        local choice=$(ui_menu "$FW_M_TITLE ($zone)" "$BTN_OK:" \
            "SVC" "$FW_M_SVC" \
            "PRT" "$FW_M_PRT" \
            "RCH" "$FW_M_RCH" \
            "GLB" "$FW_M_GLOBAL" \
            "ZONE" "$D_ZONE")
            
        case "$choice" in
            "SVC") fw_manage_list "$zone" "service" ;;
            "PRT") fw_manage_list "$zone" "port" ;;
            "RCH") fw_manage_list "$zone" "rich-rule" ;;
            "GLB") fw_global_settings "$zone" ;;
            "ZONE")
                local zones=$(firewall-cmd --get-zones)
                local z_items=()
                for z in $zones; do z_items+=("$z" "Zone"); done
                local sel=$(ui_menu "$D_ZONE" "$BTN_OK:" "${z_items[@]}")
                [[ -n "$sel" ]] && zone="$sel" ;;
            *) break ;;
        esac
    done
}

# ==============================================================================
# MODUŁ DNS (BIND)
# ==============================================================================

get_zone_file() {
    local zname="$1"
    local zfile_rel=$(awk -v zone="$zname" '
        $0 ~ "zone \"" zone "\"" { in_zone=1 }
        in_zone && $1 == "file" { gsub(/"|;/, "", $2); print $2; exit }
        in_zone && $0 ~ "}" { in_zone=0 }
    ' "$CONF_NAMED")
    if [[ -n "$zfile_rel" ]]; then
        if [[ "$zfile_rel" == /* ]]; then echo "$zfile_rel"; else echo "/var/lib/named/$zfile_rel"; fi
    fi
}

increment_serial() {
    local file="$1"
    local today=$(date +%Y%m%d)
    local serial_line=$(grep -i 'serial' "$file")
    if [[ -n "$serial_line" ]]; then
        local current_serial=$(echo "$serial_line" | grep -oE '[0-9]{10}')
        if [[ -n "$current_serial" ]]; then
            local current_date=${current_serial:0:8}
            local current_rev=${current_serial:8:2}
            if [[ "$current_date" == "$today" ]]; then
                local new_rev=$((10#$current_rev + 1))
                local new_rev_str=$(printf "%02d" $new_rev)
                local new_serial="${today}${new_rev_str}"
            else
                local new_serial="${today}01"
            fi
            sed -i -E "s/$current_serial/$new_serial/" "$file"
        fi
    fi
}

dns_record_add() {
    local zname=$1
    local file=$2
    local ztype="FWD"
    [[ "$zname" == *".in-addr.arpa" ]] && ztype="REV"
    local r_name=$(ui_input "$DNS_REC_ADD" "$DNS_L_REC_N")
    [[ -z "$r_name" ]] && return
    local type_options=()
    if [[ "$ztype" == "REV" ]]; then type_options=("PTR" "PTR" "NS" "NS")
    else type_options=("A" "A" "AAAA" "AAAA" "CNAME" "CNAME" "MX" "MX" "TXT" "TXT" "NS" "NS"); fi
    local r_type=$(ui_menu "$DNS_L_REC_T" "$BTN_OK:" "${type_options[@]}")
    [[ -z "$r_type" ]] && return
    local r_val=$(ui_input "$DNS_REC_ADD" "$DNS_L_REC_V")
    [[ -z "$r_val" ]] && return
    echo -e "${r_name}\tIN\t${r_type}\t${r_val}" >> "$file"
    increment_serial "$file"
    ui_msg "OK" "$DNS_M_REC_OK"
    systemctl restart named
}

dns_records_menu() {
    local zname=$1
    local file=$(get_zone_file "$zname")
    [[ -z "$file" || ! -f "$file" ]] && { ui_msg "$C_ERR" "$DNS_ERR_FILE"; return; }
    while true; do
        local items=("ADD" "$DNS_REC_ADD")
        while IFS= read -r line; do
            local ln=$(echo "$line" | cut -d':' -f1)
            local txt=$(echo "$line" | cut -d':' -f2-)
            items+=("$ln" "$txt")
        done < <(awk '/^(\$|;|[ \t]*$)/ {next} {print NR ":" $0}' "$file")
        local choice=$(ui_menu "$DNS_REC_TITLE $zname" "$BTN_OK:" "${items[@]}")
        case "$choice" in
            "") break ;;
            "ADD") dns_record_add "$zname" "$file" ;;
            *)
                local ask=$(printf "$DNS_ASK_DEL" "$choice")
                ui_yesno "$DNS_Z_DEL" "$ask"
                [[ $? -eq 0 ]] && { sed -i "${choice}d" "$file"; increment_serial "$file"; systemctl restart named; } ;;
        esac
    done
}

dns_add_zone() {
    local ztype=$(ui_menu "$DNS_ADD_TYPE" "$BTN_OK:" "FWD" "$DNS_ADD_FWD" "REV" "$DNS_ADD_REV")
    [[ -z "$ztype" ]] && return
    local zname=$(ui_input "$DNS_M_ADD" "$DNS_ADD_NAME")
    [[ -z "$zname" ]] && return
    local soa_name="$zname"
    [[ "$ztype" == "REV" ]] && soa_name=$(ui_input "SOA" "$DNS_L_SOA")
    [[ -z "$soa_name" ]] && return
    local zfile="${zname}.zone"
    local full_path="${DIR_NAMED_MASTER}/${zfile}"
    if ! grep -q "zone \"$zname\"" $CONF_NAMED; then
        echo -e "\nzone \"$zname\" IN {\n    type master;\n    file \"master/$zfile\";\n};" >> $CONF_NAMED
    fi
    mkdir -p $DIR_NAMED_MASTER
    if [[ ! -f "$full_path" ]]; then
        cat <<EOF > "$full_path"
\$TTL 86400
@   IN  SOA ${soa_name}. root.${soa_name}. (
            $(date +%Y%m%d)01 ; Serial
            3600       ; Refresh
            1800       ; Retry
            604800     ; Expire
            86400 )    ; Minimum TTL
@   IN  NS  ${soa_name}.
EOF
    fi
    systemctl restart named
    ui_yesno "OK" "$DNS_ASK_ADD_REC" && dns_record_add "$zname" "$full_path"
}

dns_global_settings() {
    while true; do
        local choice=$(ui_menu "$DNS_M_GLOBAL" "$BTN_OK:" \
            "1" "$DNS_L_FWD" \
            "2" "IPv4 / IPv6 Toggle" \
            "3" "$DNS_L_AQ" \
            "4" "Recursion Toggle" \
            "5" "Toggle Firewall (dns)" \
            "6" "nano $CONF_NAMED")
        case "$choice" in
            1)
                local fwd=$(ui_input "Forwarders" "$DNS_L_FWD")
                if [[ -n "$fwd" ]]; then
                    if grep -q "forwarders {" $CONF_NAMED; then sed -i "s/forwarders {.*};/forwarders { $fwd };/" $CONF_NAMED
                    else sed -i "/options {/a \ \ \ \ forwarders { $fwd };" $CONF_NAMED; fi
                fi ;;
            2)
                if grep -q "listen-on-v6 { any; };" $CONF_NAMED; then
                    sed -i 's/listen-on-v6 { any; };/listen-on-v6 { none; };/' $CONF_NAMED
                    ui_msg "DNS" "$DNS_M_V4"
                else
                    sed -i 's/listen-on-v6 { none; };/listen-on-v6 { any; };/' $CONF_NAMED
                    ui_msg "DNS" "$DNS_M_V6"
                fi ;;
            3)
                local aq=$(ui_input "Allow-Query" "$DNS_L_AQ")
                if [[ -n "$aq" ]]; then
                    if grep -q "allow-query {" $CONF_NAMED; then sed -i "s|allow-query {.*};|allow-query { $aq };|" $CONF_NAMED
                    else sed -i "/options {/a \ \ \ \ allow-query { $aq };" $CONF_NAMED; fi
                fi ;;
            4)
                if grep -q "recursion yes;" $CONF_NAMED; then sed -i 's/recursion yes;/recursion no;/' $CONF_NAMED
                else sed -i 's/recursion no;/recursion yes;/' $CONF_NAMED; fi ;;
            5) toggle_fw_service "dns" ;;
            6) nano "$CONF_NAMED" ;;
            *) break ;;
        esac
    done
    systemctl restart named 2>/dev/null
}

dns_menu() {
    check_pkg bind || return
    service_dashboard "named" "$DNS_M_TITLE" "dns_stats" || return
    while true; do
        local zones=$(grep "^zone " $CONF_NAMED | grep -v 'type hint' | awk -F'"' '{print $2}' | grep -v '^\.')
        local items=("ADD" "$DNS_M_ADD" "GLOBAL" "$DNS_M_GLOBAL" "CHECK" "$DNS_M_CHECK")
        for z in $zones; do [[ -n "$z" ]] && items+=("$z" "$z") done
        local choice=$(ui_menu "$DNS_M_TITLE" "$BTN_OK:" "${items[@]}")
        case "$choice" in
            "ADD") dns_add_zone ;;
            "GLOBAL") dns_global_settings ;;
            "CHECK") 
                named-checkconf > /tmp/dns_check.txt 2>&1
                if [[ ! -s /tmp/dns_check.txt ]]; then echo "$C_OK_MSG" > /tmp/dns_check.txt; fi
                ui_text "$C_RESULT" /tmp/dns_check.txt ;;
            "") break ;;
            *) # Opcje strefy
                local z_act=$(ui_menu "$DNS_Z_TITLE $choice" "$BTN_OK:" "1" "$DNS_Z_RECORDS" "2" "$DNS_Z_DEL")
                [[ "$z_act" == "1" ]] && dns_records_menu "$choice"
                if [[ "$z_act" == "2" ]]; then
                    ui_yesno "$DNS_Z_DEL" "$choice?"
                    if [[ $? -eq 0 ]]; then
                        local zf=$(get_zone_file "$choice")
                        sed -i "/zone \"$choice\"/,/};/d" $CONF_NAMED
                        [[ -n "$zf" && -f "$zf" ]] && rm -f "$zf"
                        systemctl restart named
                    fi
                fi ;;
        esac
    done
}

# ==============================================================================
# MODUŁ DHCP
# ==============================================================================

dhcp_interface_setup() {
    local current_ifaces=""
    [[ -f "$CONF_DHCPD_SYS" ]] && current_ifaces=$(grep "^DHCPD_INTERFACE=" "$CONF_DHCPD_SYS" | cut -d'"' -f2 | cut -d"'" -f2)
    local all_ifaces=$(ip -o link show | awk -F': ' '{print $2}' | grep -vE 'lo')
    local checklist_args=()
    for iface in $all_ifaces; do
        local status="off"
        [[ " $current_ifaces " =~ " $iface " ]] && status="on"
        checklist_args+=("$iface" "Interface" "$status")
    done
    local choice=$(dialog --colors --title "DHCP Interfaces" --checklist "$DHCP_L_IF" 15 60 5 "${checklist_args[@]}" 3>&1 1>&2 2>&3)
    if [[ $? -eq 0 ]]; then
        local clean_choice=$(echo "$choice" | tr -d '"')
        if grep -q "^DHCPD_INTERFACE=" "$CONF_DHCPD_SYS"; then sed -i "s/^DHCPD_INTERFACE=.*/DHCPD_INTERFACE=\"$clean_choice\"/" "$CONF_DHCPD_SYS"
        else echo "DHCPD_INTERFACE=\"$clean_choice\"" >> "$CONF_DHCPD_SYS"; fi
        ui_msg "OK" "$clean_choice"
    fi
}

dhcp_global_settings() {
    while true; do
        local choice=$(ui_menu "Global DHCP" "$BTN_OK:" \
            "1" "$DHCP_L_IF" \
            "2" "Lease Times" \
            "3" "Toggle Firewall (dhcp)" \
            "4" "nano $CONF_DHCPD")
        case "$choice" in
            1) dhcp_interface_setup ;;
            2)
                local dlt=$(ui_input "DHCP" "$DHCP_L_DLT" "600")
                local mlt=$(ui_input "DHCP" "$DHCP_L_MLT" "7200")
                if [[ -n "$dlt" && -n "$mlt" ]]; then
                    sed -i '/^default-lease-time/d' "$CONF_DHCPD"
                    sed -i '/^max-lease-time/d' "$CONF_DHCPD"
                    sed -i "1i max-lease-time $mlt;" "$CONF_DHCPD"
                    sed -i "1i default-lease-time $dlt;" "$CONF_DHCPD"
                fi ;;
            3) toggle_fw_service "dhcp" ;;
            4) nano "$CONF_DHCPD" ;;
            *) break ;;
        esac
    done
    systemctl restart dhcpd 2>/dev/null
}

get_subnet_end_line() {
    local subip="$1"
    awk -v subip="$subip" '
    $0 ~ "subnet " subip { in_sub=1; brace=0; if($0~/{/) brace=1; next }
    in_sub {
        if ($0 ~ /{/) brace++;
        if ($0 ~ /}/) { brace--; if (brace == 0) { print NR; exit } }
    }' "$CONF_DHCPD"
}

dhcp_subnet_options() {
    local subip="$1"
    while true; do
        local title=$(printf "$DHCP_L_SUB_MAN" "$subip")
        local choice=$(ui_menu "$title" "$BTN_OK:" \
            "OPTS" "$DHCP_S_OPTS" \
            "RESV" "$DHCP_S_RESV" \
            "DEL" "$BTN_CANCEL")
            
        case "$choice" in
            "OPTS")
                while true; do
                    local items=("ADD" "$DHCP_M_ADD")
                    while IFS= read -r line; do
                        local ln=$(echo "$line" | cut -d':' -f1)
                        local txt=$(echo "$line" | cut -d':' -f2-)
                        items+=("$ln" "$txt")
                    done < <(awk -v subip="$subip" '
                        $0 ~ "subnet " subip { in_sub=1; brace=0; if($0~/{/) brace=1; next }
                        in_sub {
                            if ($0 ~ /{/) brace++
                            if ($0 ~ /}/) { brace--; if(brace==0) exit }
                            if (brace == 1 && $0 ~ /^[ \t]*(option|default-lease-time|max-lease-time|range)/) {
                                sub(/^[ \t]+/, "", $0); print NR ":" $0
                            }
                        }' "$CONF_DHCPD")
                    local opt_choice=$(ui_menu "$DHCP_S_OPTS" "$BTN_OK:" "${items[@]}")
                    [[ -z "$opt_choice" ]] && break
                    if [[ "$opt_choice" == "ADD" ]]; then
                        local o_name=$(ui_input "Option" "$DHCP_L_OPT_N")
                        local o_val=$(ui_input "Value" "$DHCP_L_OPT_V")
                        if [[ -n "$o_name" && -n "$o_val" ]]; then
                            sed -i "/^[ \t]*subnet $subip /a \ \ \ \ option $o_name $o_val;" "$CONF_DHCPD"
                        fi
                    else
                        ui_yesno "$BTN_CANCEL" "$opt_choice?" && sed -i "${opt_choice}d" "$CONF_DHCPD"
                    fi
                done ;;
            "RESV")
                while true; do
                    local items=("ADD" "$DHCP_M_ADD")
                    while IFS= read -r line; do
                        local ln=$(echo "$line" | cut -d':' -f1)
                        local txt=$(echo "$line" | cut -d':' -f2-)
                        items+=("$ln" "$txt")
                    done < <(awk -v subip="$subip" '
                        $0 ~ "subnet " subip { in_sub=1; brace=0; if($0~/{/) brace=1; next }
                        in_sub {
                            if ($0 ~ /^[ \t]*host /) { print NR ":" $0 }
                            if ($0 ~ /{/) brace++
                            if ($0 ~ /}/) { brace--; if(brace==0) exit }
                        }' "$CONF_DHCPD")
                    local res_choice=$(ui_menu "$DHCP_S_RESV" "$BTN_OK:" "${items[@]}")
                    [[ -z "$res_choice" ]] && break
                    if [[ "$res_choice" == "ADD" ]]; then
                        local h_name=$(ui_input "Host" "$DHCP_L_H_N")
                        local h_mac=$(ui_input "MAC" "$DHCP_L_H_M")
                        local h_ip=$(ui_input "IP" "$DHCP_L_H_I")
                        local end_line=$(get_subnet_end_line "$subip")
                        if [[ -n "$end_line" && -n "$h_name" ]]; then
                            sed -i "$((end_line - 1))a \ \ \ \ host $h_name { hardware ethernet $h_mac; fixed-address $h_ip; }" "$CONF_DHCPD"
                        fi
                    else
                        local ask_r=$(printf "$DHCP_ASK_DEL_R" "$res_choice")
                        ui_yesno "$BTN_CANCEL" "$ask_r" && sed -i "${res_choice},/}/d" "$CONF_DHCPD"
                    fi
                done ;;
            "DEL")
                local ask_s=$(printf "$DHCP_ASK_DEL_SUB" "$subip")
                ui_yesno "$BTN_CANCEL" "$ask_s"
                if [[ $? -eq 0 ]]; then
                    local start_line=$(awk -v subip="$subip" '$0 ~ "subnet " subip {print NR; exit}' "$CONF_DHCPD")
                    local end_line=$(get_subnet_end_line "$subip")
                    [[ -n "$start_line" && -n "$end_line" ]] && sed -i "${start_line},${end_line}d" "$CONF_DHCPD"
                    break
                fi ;;
            *) break ;;
        esac
    done
    systemctl restart dhcpd 2>/dev/null
}

dhcp_menu() {
    check_pkg dhcp-server || return
    service_dashboard "dhcpd" "$DHCP_M_TITLE" "dhcp_stats" || return
    while true; do
        local items=("ADD" "$DHCP_M_ADD" "GLOBAL" "$DHCP_M_GLOBAL" "CHECK" "$DHCP_M_CHECK")
        while IFS= read -r line; do
            local subip=$(echo "$line" | awk '{print $2}')
            items+=("$subip" "$subip")
        done < <(grep "^[ \t]*subnet " "$CONF_DHCPD")
        local choice=$(ui_menu "$DHCP_M_TITLE" "$BTN_OK:" "${items[@]}")
        case "$choice" in
            "ADD")
                local sub=$(ui_input "DHCP" "$DHCP_L_SUB")
                local mask=$(ui_input "DHCP" "$DHCP_L_MASK")
                local r1=$(ui_input "DHCP" "$DHCP_L_R1")
                local r2=$(ui_input "DHCP" "$DHCP_L_R2")
                if [[ -n "$sub" && -n "$mask" ]]; then
                    echo -e "\nsubnet $sub netmask $mask {\n    range $r1 $r2;\n}" >> "$CONF_DHCPD"
                    systemctl restart dhcpd
                fi ;;
            "GLOBAL") dhcp_global_settings ;;
            "CHECK") 
                dhcpd -t > /tmp/dhcp_check.txt 2>&1
                if [[ ! -s /tmp/dhcp_check.txt ]]; then echo "$C_OK_MSG" > /tmp/dhcp_check.txt; fi
                ui_text "$C_RESULT" /tmp/dhcp_check.txt ;;
            "") break ;;
            *) dhcp_subnet_options "$choice" ;;
        esac
    done
}

# ==============================================================================
# MODUŁ SAMBA
# ==============================================================================

smb_manage_users() {
    while true; do
        local menu_items=()
        menu_items+=("ADD" "$SMB_L_U_ADD")
        
        local users=$(pdbedit -L 2>/dev/null | cut -d':' -f1)
        for u in $users; do
            menu_items+=("$u" "$SMB_L_U_MAN")
        done
        
        local choice=$(ui_menu "$SMB_M_USERS" "$BTN_OK:" "${menu_items[@]}")
        [[ -z "$choice" ]] && break
            
        case "$choice" in
            "ADD")
                local uname=$(ui_input "$SMB_L_U_ADD" "$SMB_L_U_NEW")
                [[ -z "$uname" ]] && continue
                
                if ! id "$uname" &>/dev/null; then
                    local ask_u=$(printf "$SMB_L_U_SYS" "$uname")
                    ui_yesno "$SMB_L_U_ADD" "$ask_u"
                    if [[ $? -eq 0 ]]; then
                        useradd -M -s /sbin/nologin "$uname"
                    else
                        ui_msg "$C_ERR" "$SMB_L_U_ERR_SYS"
                        continue
                    fi
                fi
                
                local pass1=$(dialog --colors --title "$SMB_L_U_PASS" --passwordbox "$SMB_L_U_PASS" 8 50 3>&1 1>&2 2>&3)
                [[ -z "$pass1" ]] && continue
                local pass2=$(dialog --colors --title "$SMB_L_U_CONF" --passwordbox "$SMB_L_U_CONF" 8 50 3>&1 1>&2 2>&3)
                
                if [[ "$pass1" != "$pass2" ]]; then
                    ui_msg "$C_ERR" "$SMB_L_U_MISM"
                    continue
                fi
                
                (echo "$pass1"; echo "$pass1") | smbpasswd -s -a "$uname" >/dev/null 2>&1
                if [[ $? -eq 0 ]]; then
                    ui_msg "OK" "$SMB_L_U_OK"
                else
                    ui_msg "$C_ERR" "$SMB_L_U_FAIL"
                fi
                ;;
            *)
                local act_title=$(printf "$SMB_L_U_ACT" "$choice")
                local u_action=$(ui_menu "$act_title" "$BTN_OK:" "1" "$SMB_L_U_PCH" "2" "$SMB_L_U_DEL")
                case "$u_action" in
                    1)
                        local pass1=$(dialog --colors --title "$SMB_L_U_PCH" --passwordbox "$SMB_L_U_PASS" 8 50 3>&1 1>&2 2>&3)
                        [[ -z "$pass1" ]] && continue
                        local pass2=$(dialog --colors --title "$SMB_L_U_CONF" --passwordbox "$SMB_L_U_CONF" 8 50 3>&1 1>&2 2>&3)
                        [[ "$pass1" != "$pass2" ]] && { ui_msg "$C_ERR" "$SMB_L_U_MISM"; continue; }
                        (echo "$pass1"; echo "$pass1") | smbpasswd -s "$choice" >/dev/null 2>&1
                        ui_msg "OK" "$SMB_L_U_OK" ;;
                    2)
                        local ask_d=$(printf "$SMB_L_U_ASK_DEL" "$choice")
                        ui_yesno "$SMB_L_U_DEL" "$ask_d"
                        if [[ $? -eq 0 ]]; then
                            smbpasswd -x "$choice" >/dev/null 2>&1
                            ui_msg "OK" "$SMB_L_U_DEL_OK"
                        fi ;;
                esac
                ;;
        esac
    done
}

smb_global_settings() {
    while true; do
        local choice=$(ui_menu "$SMB_M_GLOBAL" "$BTN_OK:" \
            "1" "$SMB_L_G_WG" \
            "2" "$SMB_L_G_DESC" \
            "3" "$SMB_L_G_IF" \
            "4" "Toggle Firewall (samba)" \
            "5" "nano $CONF_SMB")
            
        case "$choice" in
            1)
                local wg=$(ui_input "Workgroup" "$SMB_L_G_WG")
                if [[ -n "$wg" ]]; then
                    if grep -q "^[ \t]*workgroup[ \t]*=" "$CONF_SMB"; then
                        sed -i "s/^[ \t]*workgroup[ \t]*=.*/   workgroup = $wg/" "$CONF_SMB"
                    else
                        sed -i "/\[global\]/a \ \ \ \ workgroup = $wg" "$CONF_SMB"
                    fi
                fi ;;
            2)
                local desc=$(ui_input "Server String" "$SMB_L_G_DESC")
                if [[ -n "$desc" ]]; then
                    if grep -q "^[ \t]*server string[ \t]*=" "$CONF_SMB"; then
                        sed -i "s/^[ \t]*server string[ \t]*=.*/   server string = $desc/" "$CONF_SMB"
                    else
                        sed -i "/\[global\]/a \ \ \ \ server string = $desc" "$CONF_SMB"
                    fi
                fi ;;
            3)
                local bind=$(ui_input "Interfaces" "$SMB_L_G_IF")
                if [[ -n "$bind" ]]; then
                    sed -i '/^[ \t]*interfaces[ \t]*=/d' "$CONF_SMB"
                    sed -i '/^[ \t]*bind interfaces only[ \t]*=/d' "$CONF_SMB"
                    sed -i "/\[global\]/a \ \ \ \ bind interfaces only = yes\n   interfaces = lo $bind" "$CONF_SMB"
                fi ;;
            4) toggle_fw_service "samba" ;;
            5) nano "$CONF_SMB" ;;
            *) break ;;
        esac
    done
    systemctl restart smb nmb 2>/dev/null
}

smb_add_share() {
    local sname=$(ui_input "$SMB_M_ADD" "$SMB_L_S_N")
    [[ -z "$sname" ]] && return
    
    local spath=$(ui_input "$SMB_M_ADD" "$SMB_L_S_P")
    [[ -z "$spath" ]] && return
    
    local sbrowse=$(ui_menu "$SMB_L_S_B" "$BTN_OK:" "yes" "$L_YES_V" "no" "$L_NO_H")
    [[ -z "$sbrowse" ]] && sbrowse="yes"

    local sro=$(ui_menu "$SMB_L_S_RO" "$BTN_OK:" "no" "$L_RW_V" "yes" "$L_RO_V")
    [[ -z "$sro" ]] && sro="no"
    
    local sguest=$(ui_menu "$SMB_L_S_G" "$BTN_OK:" "no" "$L_G_N" "yes" "$L_G_V")
    [[ -z "$sguest" ]] && sguest="no"

    if [[ ! -d "$spath" ]]; then
        local ask_dir=$(printf "$SMB_L_S_DIR" "$spath")
        ui_yesno "$SMB_M_ADD" "$ask_dir"
        [[ $? -eq 0 ]] && { mkdir -p "$spath"; chmod 777 "$spath"; }
    fi

    echo -e "\n[$sname]\n    path = $spath\n    browseable = $sbrowse\n    read only = $sro\n    guest ok = $sguest" >> "$CONF_SMB"
    local ok_msg=$(printf "$SMB_L_S_OK" "$sname")
    ui_msg "OK" "$ok_msg"
    systemctl restart smb nmb 2>/dev/null
}

get_share_bounds() {
    local sname="$1"
    awk -v s="$sname" '
        { line=$0; gsub(/^[ \t]+|[ \t]+$/, "", line) }
        line == "[" s "]" { start=NR; in_share=1; next }
        in_share && line ~ /^\[.*\]$/ { end=NR-1; exit }
        END { if(in_share && !end) end=NR; if(start) print start ":" end }
    ' "$CONF_SMB"
}

smb_share_options() {
    local sname="$1"
    while true; do
        local bounds=$(get_share_bounds "$sname")
        local start=$(echo $bounds | cut -d':' -f1)
        local end=$(echo $bounds | cut -d':' -f2-)
        
        [[ -z "$start" ]] && { ui_msg "$C_ERR" "$SMB_L_S_NOT"; break; }

        local items=("ADD" "$SMB_M_ADD")
        while IFS= read -r line; do
            local ln=$(echo "$line" | cut -d':' -f1)
            local txt=$(echo "$line" | cut -d':' -f2-)
            if [[ ! "$txt" =~ ^[[:space:]]*\[ ]] && [[ ! "$txt" =~ ^[[:space:]]*# ]] && [[ ! "$txt" =~ ^[[:space:]]*$ ]]; then
                items+=("$ln" "$(echo "$txt" | sed 's/^[ \t]*//')")
            fi
        done < <(sed -n "${start},${end}p" "$CONF_SMB" | awk -v offset=$start '{print NR+offset-1 ":" $0}')

        local title=$(printf "$SMB_L_S_MAN" "$sname")
        local choice=$(ui_menu "$title" "$BTN_OK:" "${items[@]}")
        [[ -z "$choice" ]] && break
        
        if [[ "$choice" == "ADD" ]]; then
            local key=$(ui_input "Param" "$SMB_L_S_PAR")
            local val=$(ui_input "Value" "$SMB_L_S_VAL")
            [[ -n "$key" ]] && sed -i "${end}a \ \ \ \ $key = $val" "$CONF_SMB"
        else
            ui_yesno "$BTN_CANCEL" "$SMB_ASK_DEL_P" && sed -i "${choice}d" "$CONF_SMB"
        fi
        systemctl restart smb nmb 2>/dev/null
    done
}

smb_shares_menu() {
    while true; do
        local items=("ADD" "$SMB_M_ADD")
        local shares=$(grep "^[ \t]*\[" "$CONF_SMB" | grep -v -i "\[global\]" | tr -d '[]' | sed 's/^[ \t]*//')
        for s in $shares; do items+=("$s" "$s") done
        
        local choice=$(ui_menu "$SMB_M_SHARES" "$BTN_OK:" "${items[@]}")
        [[ -z "$choice" ]] && break
        
        case "$choice" in
            "ADD") smb_add_share ;;
            *) smb_share_options "$choice" ;;
        esac
    done
}

samba_menu() {
    check_pkg samba || return
    service_dashboard "smb" "$SMB_M_TITLE" "smb_stats" || return
    while true; do
        local items=("SHARES" "$SMB_M_SHARES" "USERS" "$SMB_M_USERS" "GLOBAL" "$SMB_M_GLOBAL" "CHECK" "$SMB_M_CHECK")
        local choice=$(ui_menu "$SMB_M_TITLE" "$BTN_OK:" "${items[@]}")
        case "$choice" in
            "SHARES") smb_shares_menu ;;
            "USERS") smb_manage_users ;;
            "GLOBAL") smb_global_settings ;;
            "CHECK")
                testparm -s > /tmp/smb_check.txt 2>&1
                ui_text "$C_RESULT" /tmp/smb_check.txt ;;
            "") break ;;
        esac
    done
}

# ==============================================================================
# MODUŁ FTP (VSFTPD)
# ==============================================================================

ftp_cfg_get() { grep "^$1=" "$CONF_FTP" | cut -d'=' -f2; }
ftp_cfg_set() {
    local key="$1"; local val="$2"
    if grep -q "^$key=" "$CONF_FTP"; then
        sed -i "s/^$key=.*/$key=$val/" "$CONF_FTP"
    else
        echo "$key=$val" >> "$CONF_FTP"
    fi
}

ftp_menu_anon() {
    while true; do
        local anon=$(ftp_cfg_get "anonymous_enable")
        local up=$(ftp_cfg_get "anon_upload_enable")
        local mkdir=$(ftp_cfg_get "anon_mkdir_write_enable")
        local root=$(ftp_cfg_get "anon_root")
        
        local choice=$(ui_menu "$FTP_M_ANON" "$BTN_OK:" \
            "EN" "Toggle Access (Currently: ${anon:-NO})" \
            "UP" "Toggle Uploads (${up:-NO})" \
            "MK" "Toggle MKDIR (${mkdir:-NO})" \
            "ROOT" "anon_root: ${root:-/srv/ftp}")
            
        case "$choice" in
            "EN") [[ "$anon" == "YES" ]] && ftp_cfg_set "anonymous_enable" "NO" || ftp_cfg_set "anonymous_enable" "YES" ;;
            "UP") [[ "$up" == "YES" ]] && ftp_cfg_set "anon_upload_enable" "NO" || ftp_cfg_set "anon_upload_enable" "YES" ;;
            "MK") [[ "$mkdir" == "YES" ]] && ftp_cfg_set "anon_mkdir_write_enable" "NO" || ftp_cfg_set "anon_mkdir_write_enable" "YES" ;;
            "ROOT")
                local nr=$(ui_input "FTP" "$FTP_L_ROOT" "$root")
                [[ -n "$nr" ]] && ftp_cfg_set "anon_root" "$nr" ;;
            *) break ;;
        esac
    done
}

ftp_menu_local() {
    while true; do
        local loc=$(ftp_cfg_get "local_enable")
        local write=$(ftp_cfg_get "write_enable")
        local chroot=$(ftp_cfg_get "chroot_local_user")
        local root=$(ftp_cfg_get "local_root")
        
        local choice=$(ui_menu "$FTP_M_LOCAL" "$BTN_OK:" \
            "EN" "Toggle Local Login (${loc:-NO})" \
            "WR" "Toggle Write Access (${write:-NO})" \
            "CH" "Toggle Chroot Jail (${chroot:-NO})" \
            "ROOT" "local_root: ${root:-None}")
            
        case "$choice" in
            "EN") [[ "$loc" == "YES" ]] && ftp_cfg_set "local_enable" "NO" || ftp_cfg_set "local_enable" "YES" ;;
            "WR") [[ "$write" == "YES" ]] && ftp_cfg_set "write_enable" "NO" || ftp_cfg_set "write_enable" "YES" ;;
            "CH") [[ "$chroot" == "YES" ]] && ftp_cfg_set "chroot_local_user" "NO" || ftp_cfg_set "chroot_local_user" "YES" ;;
            "ROOT")
                local nr=$(ui_input "FTP" "$FTP_L_ROOT" "$root")
                [[ -n "$nr" ]] && ftp_cfg_set "local_root" "$nr" ;;
            *) break ;;
        esac
    done
}

ftp_menu_net() {
    while true; do
        local port=$(ftp_cfg_get "listen_port")
        local pasv=$(ftp_cfg_get "pasv_enable")
        local pmin=$(ftp_cfg_get "pasv_min_port")
        local pmax=$(ftp_cfg_get "pasv_max_port")
        
        local choice=$(ui_menu "$FTP_M_NET" "$BTN_OK:" \
            "PORT" "$FTP_L_PORT [${port:-21}]" \
            "PASV" "Toggle Passive Mode (${pasv:-NO})" \
            "PMIN" "$FTP_L_PASV_MIN [${pmin:-0}]" \
            "PMAX" "$FTP_L_PASV_MAX [${pmax:-0}]")
            
        case "$choice" in
            "PORT") local np=$(ui_input "FTP" "$FTP_L_PORT" "$port"); [[ -n "$np" ]] && ftp_cfg_set "listen_port" "$np" ;;
            "PASV") [[ "$pasv" == "YES" ]] && ftp_cfg_set "pasv_enable" "NO" || ftp_cfg_set "pasv_enable" "YES" ;;
            "PMIN") local np=$(ui_input "FTP" "$FTP_L_PASV_MIN" "$pmin"); [[ -n "$np" ]] && ftp_cfg_set "pasv_min_port" "$np" ;;
            "PMAX") local np=$(ui_input "FTP" "$FTP_L_PASV_MAX" "$pmax"); [[ -n "$np" ]] && ftp_cfg_set "pasv_max_port" "$np" ;;
            *) break ;;
        esac
    done
}

ftp_menu_sec() {
    while true; do
        local ssl=$(ftp_cfg_get "ssl_enable")
        local force=$(ftp_cfg_get "force_local_logins_ssl")
        
        local choice=$(ui_menu "$FTP_M_SEC" "$BTN_OK:" \
            "SSL" "Toggle SSL/TLS (${ssl:-NO})" \
            "FORCE" "Force SSL for Logins (${force:-NO})" \
            "CERT" "Generate Default Self-Signed Cert")
            
        case "$choice" in
            "SSL") [[ "$ssl" == "YES" ]] && ftp_cfg_set "ssl_enable" "NO" || ftp_cfg_set "ssl_enable" "YES" ;;
            "FORCE") [[ "$force" == "YES" ]] && ftp_cfg_set "force_local_logins_ssl" "NO" || ftp_cfg_set "force_local_logins_ssl" "YES" ;;
            "CERT")
                ui_infobox "Generating certificate..."
                openssl req -x509 -nodes -days 365 -newkey rsa:2048 -keyout /etc/ssl/private/vsftpd.pem -out /etc/ssl/private/vsftpd.pem -subj "/C=PL/O=BetterYaST/CN=ftp.local" &>/dev/null
                ftp_cfg_set "rsa_cert_file" "/etc/ssl/private/vsftpd.pem"
                ftp_cfg_set "rsa_private_key_file" "/etc/ssl/private/vsftpd.pem"
                ui_msg "OK" "Certificate saved to /etc/ssl/private/vsftpd.pem" ;;
            *) break ;;
        esac
    done
}

ftp_menu_adv() {
    while true; do
        local banner=$(ftp_cfg_get "ftpd_banner")
        local mc=$(ftp_cfg_get "max_clients")
        local mip=$(ftp_cfg_get "max_per_ip")
        
        local choice=$(ui_menu "$FTP_M_ADV" "$BTN_OK:" \
            "BANNER" "$FTP_L_BANNER [${banner:-Default}]" \
            "MAXC" "$FTP_L_MAX_C [${mc:-0}]" \
            "MAXIP" "$FTP_L_MAX_IP [${mip:-0}]" \
            "NANO" "Edit vsftpd.conf manually")
            
        case "$choice" in
            "BANNER") local nb=$(ui_input "FTP" "$FTP_L_BANNER" "$banner"); [[ -n "$nb" ]] && ftp_cfg_set "ftpd_banner" "$nb" ;;
            "MAXC") local nb=$(ui_input "FTP" "$FTP_L_MAX_C" "$mc"); [[ -n "$nb" ]] && ftp_cfg_set "max_clients" "$nb" ;;
            "MAXIP") local nb=$(ui_input "FTP" "$FTP_L_MAX_IP" "$mip"); [[ -n "$nb" ]] && ftp_cfg_set "max_per_ip" "$nb" ;;
            "NANO") nano "$CONF_FTP" ;;
            *) break ;;
        esac
    done
}

ftp_menu() {
    check_pkg vsftpd || return
    [[ ! -f "$CONF_FTP" ]] && touch "$CONF_FTP"
    service_dashboard "vsftpd" "$FTP_M_TITLE" "ftp_stats" || return
    
    while true; do
        local choice=$(ui_menu "$FTP_M_TITLE" "$BTN_OK:" \
            "ANON" "$FTP_M_ANON" \
            "LOC" "$FTP_M_LOCAL" \
            "NET" "$FTP_M_NET" \
            "SEC" "$FTP_M_SEC" \
            "ADV" "$FTP_M_ADV" \
            "GLB" "$FTP_M_GLOBAL" \
            "CHECK" "$FTP_M_CHECK")
            
        case "$choice" in
            "ANON") ftp_menu_anon ;;
            "LOC") ftp_menu_local ;;
            "NET") ftp_menu_net ;;
            "SEC") ftp_menu_sec ;;
            "ADV") ftp_menu_adv ;;
            "GLB") 
                local g_choice=$(ui_menu "$FTP_M_GLOBAL" "$BTN_OK:" "FW" "Toggle Firewall (ftp)" "nano" "nano $CONF_FTP")
                [[ "$g_choice" == "FW" ]] && toggle_fw_service "ftp"
                [[ "$g_choice" == "nano" ]] && nano "$CONF_FTP" ;;
            "CHECK") ui_msg "FTP" "$C_OK_MSG" ;;
            *) break ;;
        esac
    done
    systemctl restart vsftpd 2>/dev/null
}

# ==============================================================================
# GŁÓWNA PĘTLA
# ==============================================================================

main_menu() {
    while true; do
        local choice=$(ui_menu "$M_TITLE" "$M_MENU_TITLE" \
            "SAMBA" "$M_OP_SAMBA" \
            "DNS" "$M_OP_DNS" \
            "DHCP" "$M_OP_DHCP" \
            "FTP" "$M_OP_FTP" \
            "FW" "$M_OP_FW" \
            "LANG" "$M_OP_LANG" \
            "EXIT" "$M_EXIT")

        case "$choice" in
            "SAMBA") samba_menu ;;
            "DNS") dns_menu ;;
            "DHCP") dhcp_menu ;;
            "FTP") ftp_menu ;;
            "FW") fw_menu ;;
            "LANG") toggle_lang ;;
            "EXIT"|"") clear; exit 0 ;;
        esac
    done
}

main_menu
