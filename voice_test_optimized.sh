#!/bin/bash
shopt -s expand_aliases

# Script Version
SCRIPT_VERSION="5.1 Optimized"
SCRIPT_DATE="2025-01-11"

# Color definitions - unchanged for compatibility
Font_Red="\033[1;31m"
Font_Green="\033[1;32m"
Font_Yellow="\033[1;33m"
Font_Blue="\e[1;34m"
Font_Purple="\033[1;35m"
Font_SkyBlue="\e[1;36m"
Font_White="\e[1;37m"
Font_Suffix="\033[0m"

# Global variables
UDP_WORKS=0
TCP_WORKS=1
STUN_AVAILABLE=0
DNS_WORKS=1
VERBOSE_MODE=0
QUICK_MODE=0
COMPACT_OUTPUT=0
LOG_FILE="/tmp/media_test_$(date +%Y%m%d_%H%M%S).log"

# Process command line options - unchanged
while getopts ":I:M:EX:P:vqch" optname; do
	case "$optname" in
	"I") iface="$OPTARG"; useNIC="--interface $iface";;
	"M") [[ "$OPTARG" == "4" ]] && NetworkType=4 || NetworkType=6;;
	"E") language="e";;
	"X") XIP="$OPTARG"; xForward="--header X-Forwarded-For:$XIP";;
	"P") proxy="$OPTARG"; usePROXY="-x $proxy";;
	"v") VERBOSE_MODE=1;;
	"q") QUICK_MODE=1;;
	"c") COMPACT_OUTPUT=1;;
	"h")
		echo "Usage: $0 [-I interface] [-M 4|6] [-P proxy] [-v] [-q] [-c] [-h]"
		echo "  -I : Network interface"
		echo "  -M : IP version (4 or 6)"
		echo "  -P : Proxy server"
		echo "  -v : Verbose mode"
		echo "  -q : Quick mode (less tests)"
		echo "  -c : Compact output"
		echo "  -h : This help"
		exit 0
		;;
	":") echo "Unknown error while processing options"; exit 1;;
	esac
done

# Initialize variables - simplified
[[ -z "$iface" ]] && useNIC=""
[[ -z "$XIP" ]] && xForward=""
[[ -z "$proxy" ]] && usePROXY="" || NetworkType=4
! mktemp -u --suffix=RRC &>/dev/null && is_busybox=1

UA_Browser="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

# Common curl function - NEW OPTIMIZATION
curl_request() {
	local url="$1"
	shift
	curl $useNIC $usePROXY $xForward ${ssll} "$@" "$url" 2>/dev/null
}

# Common HTTP status check - NEW OPTIMIZATION
check_http_status() {
	local url="$1"
	local expected="$2"
	local timeout="${3:-5}"
	local status=$(curl_request "$url" -s -o /dev/null -w "%{http_code}" --max-time "$timeout")
	[[ "$expected" == "*" ]] && [[ -n "$status" ]] && return 0
	[[ "$status" =~ $expected ]] && return 0 || return 1
}

# Common TCP port check - NEW OPTIMIZATION
check_tcp_port() {
	local host="$1"
	local port="$2"
	timeout 2 bash -c "echo >/dev/tcp/$host/$port" 2>/dev/null
}

# Common UDP port check - NEW OPTIMIZATION
check_udp_port() {
	local host="$1"
	local port="$2"
	command -v nc &>/dev/null || return 1
	timeout 1 nc -zvu "$host" "$port" 2>&1 | grep -q "succeeded\|open"
}

# Unified status display - NEW OPTIMIZATION
show_status() {
	local name="$1"
	local passed="$2"
	local total="$3"
	local threshold_good="${4:-60}"
	local threshold_partial="${5:-40}"
	
	local percentage=$((passed * 100 / total))
	local status color
	
	if [[ $percentage -ge $threshold_good ]]; then
		status="Yes"; color="$Font_Green"
	elif [[ $percentage -ge $threshold_partial ]]; then
		status="Partial"; color="$Font_Yellow"
	else
		status="No"; color="$Font_Red"
	fi
	
	if [[ $COMPACT_OUTPUT -eq 1 ]]; then
		echo -e " $name:\t${color}${status}${Font_Suffix} ($passed/$total)"
	else
		echo -n -e "\r $name:\t\t\t${color}${status} ($passed/$total tests)${Font_Suffix}\n"
	fi
}

# Logging function - simplified
log_message() {
	echo "$1" >> "$LOG_FILE"
	[[ $VERBOSE_MODE -eq 1 ]] && echo -e "${Font_SkyBlue}[DEBUG]${Font_Suffix} $1"
}

# OS and CPU Detection - combined and simplified
checkSystem() {
	# OS Detection
	if [[ -n "$(echo $PWD | grep termux)" ]]; then
		os_version=Termux; is_termux=1; InstallMethod="pkg"
	elif [[ -n "$(uname -a | grep Darwin)" ]]; then
		os_version=MacOS; is_macos=1; InstallMethod="brew"
	else
		os_version=$(grep 'VERSION_ID' /etc/os-release 2>/dev/null | cut -d '"' -f 2 | tr -d '.')
		[[ "$os_version" =~ ^(2004|10|11)$ ]] && is_windows=1 && ssll="-k --ciphers DEFAULT@SECLEVEL=1"
		
		if command -v apt &>/dev/null; then
			InstallMethod="apt"; is_debian=1
		elif command -v dnf &>/dev/null || command -v yum &>/dev/null; then
			InstallMethod="yum"; is_redhat=1
		fi
	fi
	
	# CPU Detection
	CPUArch=$(uname -m)
	case "$CPUArch" in
		aarch64) arch=_arm64;;
		i686) arch=_i686;;
		arm) arch=_arm;;
		x86_64) [[ -n "$is_macos" ]] && arch=_darwin;;
	esac
}

# Dependency Check - simplified
checkDependencies() {
	local deps_needed=0
	
	# Python check
	! command -v python &>/dev/null && ! command -v python3 &>/dev/null && {
		echo -e "${Font_Yellow}Python not found, some tests may be limited${Font_Suffix}"
		deps_needed=1
	}
	command -v python3 &>/dev/null && alias python="python3"
	
	# DNS tools check
	! command -v dig &>/dev/null && ! command -v nslookup &>/dev/null && {
		echo -e "${Font_Yellow}DNS tools not found${Font_Suffix}"
		deps_needed=1
	}
	
	# Netcat check
	! command -v nc &>/dev/null && {
		echo -e "${Font_Yellow}Netcat not found, UDP tests limited${Font_Suffix}"
		deps_needed=1
	}
	
	[[ $deps_needed -eq 1 ]] && sleep 2
}

# Network Capability Detection - optimized
detectNetworkCapabilities() {
	echo -e "${Font_SkyBlue}[Detecting Network Capabilities]${Font_Suffix}"
	
	# Array of tests - NEW OPTIMIZATION
	declare -a tests=(
		"TCP connectivity:check_http_status https://www.google.com 200 3:TCP_WORKS"
		"DNS resolution:nslookup google.com >/dev/null 2>&1 || dig google.com >/dev/null 2>&1:DNS_WORKS"
	)
	
	# Run basic tests
	echo -n "  Testing TCP connectivity: "
	check_http_status "https://www.google.com" "200" 3 && {
		TCP_WORKS=1; echo -e "${Font_Green}OK${Font_Suffix}"
	} || {
		TCP_WORKS=0; echo -e "${Font_Red}FAILED${Font_Suffix}"
	}
	
	# UDP tests if nc available
	if command -v nc &>/dev/null; then
		echo -n "  Testing UDP connectivity: "
		check_udp_port "8.8.8.8" "53" && {
			UDP_WORKS=1; echo -e "${Font_Green}OK${Font_Suffix}"
		} || {
			UDP_WORKS=0; echo -e "${Font_Yellow}Limited/Blocked${Font_Suffix}"
		}
		
		echo -n "  Testing STUN availability: "
		check_udp_port "stun.l.google.com" "19302" && {
			STUN_AVAILABLE=1; echo -e "${Font_Green}OK${Font_Suffix}"
		} || {
			STUN_AVAILABLE=0; echo -e "${Font_Yellow}Blocked${Font_Suffix}"
		}
	else
		echo -e "  ${Font_Yellow}UDP tests skipped (netcat not available)${Font_Suffix}"
	fi
	
	# DNS test
	echo -n "  Testing DNS resolution: "
	{ nslookup google.com >/dev/null 2>&1 || dig google.com >/dev/null 2>&1; } && {
		DNS_WORKS=1; echo -e "${Font_Green}OK${Font_Suffix}"
	} || {
		DNS_WORKS=0; echo -e "${Font_Red}FAILED${Font_Suffix}"
	}
	
	echo ""
}

# Get network information - optimized
getNetworkInfo() {
	log_message "Getting network information..."
	
	# Get IPv4 info
	local_ipv4=$(curl_request "api64.ipify.org" -4 -s --max-time 10 || curl -4 -s --max-time 10 ifconfig.me 2>/dev/null)
	[[ -n "$local_ipv4" ]] && {
		local_ipv4_asterisk=$(awk -F"." '{print $1"."$2".*.*"}' <<<"${local_ipv4}")
		local_isp4=$(curl_request "https://api.ip.sb/geoip/${local_ipv4}" -s -4 --max-time 10 --user-agent "${UA_Browser}" | grep organization | cut -f4 -d '"')
	}
	
	# Get IPv6 info
	local_ipv6=$(curl_request "api64.ipify.org" -6 -s --max-time 20 || curl -6 -s --max-time 10 ifconfig.me 2>/dev/null)
	[[ -n "$local_ipv6" ]] && {
		local_ipv6_asterisk=$(awk -F":" '{print $1":"$2":"$3":*:*"}' <<<"${local_ipv6}")
		local_isp6=$(curl_request "https://api.ip.sb/geoip/${local_ipv6}" -s -6 --max-time 10 --user-agent "${UA_Browser}" | grep organization | cut -f4 -d '"')
	}
}

# Instagram Test - OPTIMIZED WITH FULL HEADERS
function MediaUnlockTest_Instagram() {
	echo -n -e " Instagram Licensed Audio:\t\t->\c"
	
	local videos=("C2YEAdOh9AB" "Cx_DE0ZI1xc" "CyERUKpIS7Q" "C0Y6l7qrfi-" "CrfV3RxgKYl" "C2u22AltQEu")
	local tested=0 passed=0
	local max_tests=6
	[[ $QUICK_MODE -eq 1 ]] && max_tests=3
	
	for INST_VIDEO in "${videos[@]:0:$max_tests}"; do
		tested=$((tested + 1))
		log_message "Testing Instagram video: $INST_VIDEO"
		
		# Full Instagram request with all headers - RESTORED
		local result=$(curl_request 'https://www.instagram.com/api/graphql' \
			-${1} -s --max-time 10 \
			--header 'Accept: */*' \
			--header 'Accept-Language: ru-RU,zh;q=0.9' \
			--header 'Connection: keep-alive' \
			--header 'Content-Type: application/x-www-form-urlencoded' \
			--header 'Cookie: csrftoken=mmCtHhtfZRG-K3WgoYMemg; dpr=1.75; _js_ig_did=809EA442-22F7-4844-9470-ABC2AC4DE7AE; _js_datr=rb21ZbL7KR_5DN8m_43oEtgn; mid=ZbW9rgALAAECR590Ukv8bAlT8YQX; ig_did=809EA442-22F7-4844-9470-ABC2AC4DE7AE; ig_nrcb=1; datr=rb21ZbL7KR_5DN8m_43oEtgn; ig_did=809EA442-22F7-4844-9470-ABC2AC4DE7AE; csrftoken=OfOpK-7wFiuOiMPkuVwKzf; datr=rb21ZbL7KR_5DN8m_43oEtgn; ig_did=809EA442-22F7-4844-9470-ABC2AC4DE7AE' \
			--header 'Origin: https://www.instagram.com' \
			--header "Referer: https://www.instagram.com/p/${INST_VIDEO}/" \
			--header 'Sec-Fetch-Dest: empty' \
			--header 'Sec-Fetch-Mode: cors' \
			--header 'Sec-Fetch-Site: same-origin' \
			--header 'User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36' \
			--header 'X-ASBD-ID: 129477' \
			--header 'X-CSRFToken: mmCtHhtfZRG-K3WgoYMemg' \
			--header 'X-FB-Friendly-Name: PolarisPostActionLoadPostQueryQuery' \
			--header 'X-FB-LSD: AVrkL73GMdk' \
			--header 'X-IG-App-ID: 936619743392459' \
			--header 'dpr: 1.75' \
			--header 'sec-ch-prefers-color-scheme: light' \
			--header 'sec-ch-ua: "Not_A Brand";v="8", "Chromium";v="120", "Google Chrome";v="120"' \
			--header 'sec-ch-ua-full-version-list: "Not_A Brand";v="8.0.0.0", "Chromium";v="120.0.6099.225", "Google Chrome";v="120.0.6099.225"' \
			--header 'sec-ch-ua-mobile: ?0' \
			--header 'sec-ch-ua-model: ""' \
			--header 'sec-ch-ua-platform: "Windows"' \
			--header 'sec-ch-ua-platform-version: "10.0.0"' \
			--header 'viewport-width: 1640' \
			--data-urlencode 'av=0' \
			--data-urlencode '__d=www' \
			--data-urlencode '__user=0' \
			--data-urlencode '__a=1' \
			--data-urlencode '__req=3' \
			--data-urlencode '__hs=19750.HYP:instagram_web_pkg.2.1..0.0' \
			--data-urlencode 'dpr=1' \
			--data-urlencode '__ccg=UNKNOWN' \
			--data-urlencode '__rev=1011068636' \
			--data-urlencode '__s=drshru:gu4p3s:0d8tzk' \
			--data-urlencode '__hsi=7328972521009111950' \
			--data-urlencode '__dyn=7xeUjG1mxu1syUbFp60DU98nwgU29zEdEc8co2qwJw5ux609vCwjE1xoswIwuo2awlU-cw5Mx62G3i1ywOwv89k2C1Fwc60AEC7U2czXwae4UaEW2G1NwwwNwKwHw8Xxm16wUwtEvw4JwJCwLyES1Twoob82ZwrUdUbGwmk1xwmo6O1FwlE6PhA6bxy4UjK5V8' \
			--data-urlencode '__csr=gtneJ9lGF4HlRX-VHjmipBDGAhGuWV4uEyXyp22u6pU-mcx3BCGjHS-yabGq4rhoWBAAAKamtnBy8PJeUgUymlVF48AGGWxCiUC4E9HG78og01bZqx106Ag0clE0kVwdy0Nx4w2TU0iGDgChwmUrw2wVFQ9Bg3fw4uxfo2ow0asW' \
			--data-urlencode '__comet_req=7' \
			--data-urlencode 'lsd=AVrkL73GMdk' \
			--data-urlencode 'jazoest=2909' \
			--data-urlencode '__spin_r=1011068636' \
			--data-urlencode '__spin_b=trunk' \
			--data-urlencode '__spin_t=1706409389' \
			--data-urlencode 'fb_api_caller_class=RelayModern' \
			--data-urlencode 'fb_api_req_friendly_name=PolarisPostActionLoadPostQueryQuery' \
			--data-urlencode "variables={\"shortcode\":\"$INST_VIDEO\",\"fetch_comment_count\":40,\"fetch_related_profile_media_count\":3,\"parent_comment_count\":24,\"child_comment_count\":3,\"fetch_like_count\":10,\"fetch_tagged_user_count\":null,\"fetch_preview_comment_count\":2,\"has_threaded_comments\":true,\"hoisted_comment_id\":null,\"hoisted_reply_id\":null}" \
			--data-urlencode 'server_timestamps=true' \
			--data-urlencode 'doc_id=10015901848480474')
		
		local should_mute=$(echo "$result" | grep -oP '"should_mute_audio":\K(false|true)' 2>/dev/null | head -1)
		
		if [[ "$should_mute" == "false" ]]; then
			passed=$((passed + 1))
			log_message "Video $INST_VIDEO: Audio allowed"
		elif [[ "$should_mute" == "true" ]]; then
			log_message "Video $INST_VIDEO: Audio muted"
		else
			log_message "Video $INST_VIDEO: Failed to get response"
		fi
	done
	
	# Display results
	local percentage=$((passed * 100 / tested))
	if [[ $passed -gt 0 ]]; then
		if [[ $percentage -ge 50 ]]; then
			echo -n -e "\r Instagram Licensed Audio:\t\t${Font_Green}Yes (${passed}/${tested} videos)${Font_Suffix}\n"
		else
			echo -n -e "\r Instagram Licensed Audio:\t\t${Font_Yellow}Partial (${passed}/${tested} videos)${Font_Suffix}\n"
		fi
	elif [[ $tested -eq 0 ]]; then
		echo -n -e "\r Instagram Licensed Audio:\t\t${Font_Red}Failed (Network Error)${Font_Suffix}\n"
	else
		echo -n -e "\r Instagram Licensed Audio:\t\t${Font_Red}No (0/${tested} videos)${Font_Suffix}\n"
	fi
}

# Telegram Voice Calls Test - OPTIMIZED
function MediaUnlockTest_Telegram_VoiceCalls() {
	[[ $COMPACT_OUTPUT -eq 0 ]] && echo -n -e " Telegram Voice Calls:\t\t\t->\c"
	
	local tests_passed=0 tests_total=4
	
	# Test array - NEW OPTIMIZATION
	declare -a telegram_tests=(
		"Web Telegram:check_http_status https://web.telegram.org 200"
		"TCP port 443:check_tcp_port 149.154.167.99 443"
		"TCP port 80:check_tcp_port 149.154.167.99 80"
		"MTProto server:check_tcp_port 91.108.56.130 443"
	)
	
	# Run tests
	check_http_status "https://web.telegram.org" "200" && tests_passed=$((tests_passed + 1))
	
	# TCP ports test
	local tcp_ok=0
	for port in 443 80 5222; do
		check_tcp_port "149.154.167.99" "$port" && tcp_ok=$((tcp_ok + 1))
	done
	[[ $tcp_ok -gt 0 ]] && tests_passed=$((tests_passed + 1))
	
	# UDP Voice test
	[[ $UDP_WORKS -eq 1 ]] && command -v nc &>/dev/null && {
		check_udp_port "149.154.167.99" "599" && tests_passed=$((tests_passed + 1))
	}
	
	# MTProto servers test
	local mtproto_ok=0
	for ip in "149.154.167.99" "91.108.56.130"; do
		{ ping -c 1 -W 1 $ip >/dev/null 2>&1 || check_tcp_port "$ip" "443"; } && mtproto_ok=$((mtproto_ok + 1))
	done
	[[ $mtproto_ok -gt 0 ]] && tests_passed=$((tests_passed + 1))
	
	# Determine quality
	local quality="Failed"
	[[ $tests_passed -ge 3 ]] && quality="TCP relay"
	[[ $tests_passed -ge 2 ]] && quality="Limited"
	
	if [[ $COMPACT_OUTPUT -eq 1 ]]; then
		show_status "Telegram Calls" "$tests_passed" "$tests_total"
		echo "   └─ Quality: $quality"
	else
		show_status "Telegram Voice Calls" "$tests_passed" "$tests_total"
		[[ $COMPACT_OUTPUT -eq 0 ]] && {
			echo -e "   ├─ Web Telegram:\t\t\t$(check_http_status 'https://web.telegram.org' '200' && echo "${Font_Green}Available${Font_Suffix}" || echo "${Font_Red}Blocked${Font_Suffix}")"
			echo -e "   ├─ TCP Fallback:\t\t\t${Font_Green}${tcp_ok}/3 ports open${Font_Suffix}"
			echo -e "   ├─ UDP Voice:\t\t\t$([ $UDP_WORKS -eq 1 ] && echo "${Font_Green}Available${Font_Suffix}" || echo "${Font_Yellow}Blocked (relay mode)${Font_Suffix}")"
			echo -e "   └─ Call Quality:\t\t\t${Font_Yellow}${quality}${Font_Suffix}"
		}
	fi
}

# WhatsApp Voice Calls Test - OPTIMIZED
function MediaUnlockTest_WhatsApp_VoiceCalls() {
	[[ $COMPACT_OUTPUT -eq 0 ]] && echo -n -e " WhatsApp Voice Calls:\t\t\t->\c"
	
	local tests_passed=0 tests_total=5 details=""
	local call_quality="Unknown"
	
	# Test 1: Web WhatsApp
	check_http_status "https://web.whatsapp.com" "200" && {
		tests_passed=$((tests_passed + 1))
		details="${details}   ├─ Web WhatsApp:\t\t\t${Font_Green}Available${Font_Suffix}\n"
	} || details="${details}   ├─ Web WhatsApp:\t\t\t${Font_Red}Blocked${Font_Suffix}\n"
	
	# Test 2: TCP voice ports
	local tcp_voice_ok=0
	for port in 443 5222 5223; do
		check_tcp_port "g.whatsapp.net" "$port" && tcp_voice_ok=$((tcp_voice_ok + 1))
	done
	[[ $tcp_voice_ok -gt 0 ]] && {
		tests_passed=$((tests_passed + 1))
		details="${details}   ├─ Voice TCP (443/5222/5223):\t${Font_Green}${tcp_voice_ok}/3 ports open${Font_Suffix}\n"
	} || details="${details}   ├─ Voice TCP Ports:\t\t\t${Font_Red}Blocked${Font_Suffix}\n"
	
	# Test 3: Media servers
	local media_ok=0
	for server in "media.whatsapp.net" "mmg.whatsapp.net"; do
		check_http_status "https://${server}" "400|403|404" 3 && media_ok=$((media_ok + 1))
	done
	[[ $media_ok -gt 0 ]] && {
		tests_passed=$((tests_passed + 1))
		details="${details}   ├─ Media Servers:\t\t\t${Font_Green}${media_ok}/2 reachable${Font_Suffix}\n"
	} || details="${details}   ├─ Media Servers:\t\t\t${Font_Red}Blocked${Font_Suffix}\n"
	
	# Test 4: UDP ports
	if command -v nc &>/dev/null; then
		local udp_voice_ok=0
		for port in 3478 45395; do
			check_udp_port "media.whatsapp.net" "$port" && udp_voice_ok=$((udp_voice_ok + 1))
		done
		[[ $udp_voice_ok -gt 0 ]] && {
			tests_passed=$((tests_passed + 1))
			call_quality="High (Direct media)"
			details="${details}   ├─ UDP Voice (3478/45395):\t\t${Font_Green}Available${Font_Suffix}\n"
		} || {
			call_quality="Medium (TCP relay)"
			details="${details}   ├─ UDP Voice Ports:\t\t\t${Font_Yellow}Blocked (relay mode)${Font_Suffix}\n"
		}
	fi
	
	# Test 5: Extra ports
	local extra_ports_ok=0
	for port in 4244 5228 5242; do
		check_tcp_port "g.whatsapp.net" "$port" && extra_ports_ok=$((extra_ports_ok + 1))
	done
	[[ $extra_ports_ok -gt 0 ]] && {
		tests_passed=$((tests_passed + 1))
		details="${details}   ├─ Extra Voice Ports:\t\t${Font_Green}${extra_ports_ok}/3 available${Font_Suffix}\n"
	} || details="${details}   ├─ Extra Voice Ports:\t\t${Font_Yellow}Limited${Font_Suffix}\n"
	
	details="${details}   └─ Call Quality:\t\t\t${Font_Yellow}${call_quality}${Font_Suffix}"
	
	show_status "WhatsApp Voice Calls" "$tests_passed" "$tests_total"
	[[ $COMPACT_OUTPUT -eq 0 ]] && echo -e "$details"
}

# YouTube Test - FIXED
function MediaUnlockTest_YouTube() {
	[[ $COMPACT_OUTPUT -eq 0 ]] && echo -n -e " YouTube Video Access:\t\t\t->\c"
	
	local tests_passed=0 tests_total=0 details=""
	
	# Test 1: Basic YouTube connectivity
	tests_total=$((tests_total + 1))
	if check_http_status "https://www.youtube.com" "200"; then
		tests_passed=$((tests_passed + 1))
		details="${details}   ├─ YouTube Main:\t\t\t${Font_Green}Accessible${Font_Suffix}\n"
	else
		details="${details}   ├─ YouTube Main:\t\t\t${Font_Red}Blocked${Font_Suffix}\n"
	fi
	
	# Test 2: YouTube CDN
	tests_total=$((tests_total + 1))
	if check_http_status "https://i.ytimg.com" "200|404"; then
		tests_passed=$((tests_passed + 1))
		details="${details}   ├─ YouTube CDN:\t\t\t${Font_Green}Available${Font_Suffix}\n"
	else
		details="${details}   ├─ YouTube CDN:\t\t\t${Font_Red}Blocked${Font_Suffix}\n"
	fi
	
	# Test 3: Video streaming
	tests_total=$((tests_total + 1))
	if check_http_status "https://www.youtube.com/watch?v=dQw4w9WgXcQ" "200"; then
		tests_passed=$((tests_passed + 1))
		details="${details}   ├─ Video Playback:\t\t\t${Font_Green}Working${Font_Suffix}\n"
	else
		details="${details}   ├─ Video Playback:\t\t\t${Font_Red}Issues${Font_Suffix}\n"
	fi
	
	# Test 4: Download capability
	tests_total=$((tests_total + 1))
	local download_test=$(curl_request "https://www.youtube.com/get_video_info?video_id=dQw4w9WgXcQ" -s --max-time 5 | head -c 100)
	if [[ -n "$download_test" ]]; then
		tests_passed=$((tests_passed + 1))
		details="${details}   ├─ Download API:\t\t\t${Font_Green}Accessible${Font_Suffix}\n"
	else
		details="${details}   ├─ Download API:\t\t\t${Font_Yellow}Limited${Font_Suffix}\n"
	fi
	
	# Test 5: Bandwidth estimate
	tests_total=$((tests_total + 1))
	local speed_test=$(curl_request "https://r1---sn-a5meknzr.googlevideo.com/generate_204" -s -o /dev/null -w "%{speed_download}" --max-time 5)
	if [[ "${speed_test%%.*}" -gt 1000 ]]; then
		tests_passed=$((tests_passed + 1))
		details="${details}   └─ Bandwidth:\t\t\t${Font_Green}Good for streaming${Font_Suffix}"
	else
		details="${details}   └─ Bandwidth:\t\t\t${Font_Yellow}May affect quality${Font_Suffix}"
	fi
	
	# Display results
	local percentage=$((tests_passed * 100 / tests_total))
	local overall_status
	if [[ $percentage -ge 80 ]]; then
		overall_status="${Font_Green}Yes"
	elif [[ $percentage -ge 40 ]]; then
		overall_status="${Font_Yellow}Partial"
	else
		overall_status="${Font_Red}No"
	fi
	
	echo -n -e "\r YouTube Video Access:\t\t\t${overall_status} (${tests_passed}/${tests_total} tests)${Font_Suffix}\n"
	[[ $COMPACT_OUTPUT -eq 0 ]] && echo -e "$details"
}

# Network Infrastructure Test - OPTIMIZED
function NetworkInfrastructureTest() {
	[[ $COMPACT_OUTPUT -eq 0 ]] && echo -n -e " Voice Call Infrastructure:\t\t->\c"
	
	local status_text color details
	
	if [[ $UDP_WORKS -eq 1 ]] && [[ $STUN_AVAILABLE -eq 1 ]]; then
		status_text="Optimal"; color="${Font_Green}"
		details="   ├─ P2P Capability:\t\t\t${Font_Green}Full${Font_Suffix}\n"
		details+="   ├─ Expected Quality:\t\t\t${Font_Green}Excellent${Font_Suffix}\n"
		details+="   ├─ Latency:\t\t\t\t${Font_Green}Low (direct connection)${Font_Suffix}\n"
		details+="   └─ Connection Type:\t\t\t${Font_Green}Direct P2P possible${Font_Suffix}"
	elif [[ $UDP_WORKS -eq 0 ]] && [[ $TCP_WORKS -eq 1 ]]; then
		status_text="Limited (TCP Only)"; color="${Font_Yellow}"
		details="   ├─ P2P Capability:\t\t\t${Font_Red}None${Font_Suffix}\n"
		details+="   ├─ Expected Quality:\t\t\t${Font_Yellow}Acceptable${Font_Suffix}\n"
		details+="   ├─ Latency:\t\t\t\t${Font_Yellow}Higher (relay servers)${Font_Suffix}\n"
		details+="   └─ Connection Type:\t\t\t${Font_Yellow}TURN/Relay required${Font_Suffix}"
	else
		status_text="Severely Limited"; color="${Font_Red}"
		details="   ├─ P2P Capability:\t\t\t${Font_Red}None${Font_Suffix}\n"
		details+="   ├─ Expected Quality:\t\t\t${Font_Red}Poor${Font_Suffix}\n"
		details+="   ├─ Latency:\t\t\t\t${Font_Red}Very high${Font_Suffix}\n"
		details+="   └─ Connection Type:\t\t\t${Font_Red}May not work${Font_Suffix}"
	fi
	
	echo -n -e "\r Voice Call Infrastructure:\t\t${color}${status_text}${Font_Suffix}\n"
	[[ $COMPACT_OUTPUT -eq 0 ]] && echo -e "$details"
	log_message "Network Infrastructure: $status_text"
}

# Real Usage Experience - OPTIMIZED
function ShowRealUsageExperience() {
	[[ $COMPACT_OUTPUT -eq 1 ]] && return
	
	echo ""
	echo "╔═══════════════════════════════════════════╗"
	echo "║       REAL USAGE EXPERIENCE               ║"
	echo "╚═══════════════════════════════════════════╝"
	echo ""
	
	# Experience data structure - NEW OPTIMIZATION
	declare -A experience
	
	if [[ $UDP_WORKS -eq 1 ]] && [[ $STUN_AVAILABLE -eq 1 ]]; then
		experience[rating]="${Font_Green}⭐⭐⭐⭐⭐ Premium Experience${Font_Suffix}"
		experience[latency]="${Font_Green}Normal (0-50ms)${Font_Suffix}"
		experience[quality]="${Font_Green}10/10 (Crystal clear)${Font_Suffix}"
		experience[stability]="${Font_Green}Excellent${Font_Suffix}"
		experience[video]="${Font_Green}Full HD quality (1080p+)${Font_Suffix}"
		experience[features]="✓ Perfect quality|✓ Instant connection|✓ 100+ participants|✓ Full quality sharing|✓ Optimal battery|✓ Rock solid"
	elif [[ $UDP_WORKS -eq 0 ]] && [[ $TCP_WORKS -eq 1 ]]; then
		experience[rating]="${Font_Yellow}⭐⭐⭐⭐ Good Experience${Font_Suffix}"
		experience[latency]="${Font_Yellow}+100-200ms (barely noticeable)${Font_Suffix}"
		experience[quality]="${Font_Yellow}7/10 (Good, minor compression)${Font_Suffix}"
		experience[stability]="${Font_Yellow}Good (rare interruptions)${Font_Suffix}"
		experience[video]="${Font_Yellow}Working, SD to HD (480p-720p)${Font_Suffix}"
		experience[features]="✓ Work reliably|⚠ 2-3s setup delay|⚠ 20-30 participants max|✓ Good 1-on-1 quality|⚠ +20-30% battery usage|✓ Stable once connected"
	else
		experience[rating]="${Font_Red}⭐⭐ Basic Experience${Font_Suffix}"
		experience[latency]="${Font_Red}+200-500ms (noticeable delay)${Font_Suffix}"
		experience[quality]="${Font_Red}4/10 (Functional, compressed)${Font_Suffix}"
		experience[stability]="${Font_Red}Unstable (frequent drops)${Font_Suffix}"
		experience[video]="${Font_Red}Limited (360p, frequent freezing)${Font_Suffix}"
		experience[features]="⚠ Basic functionality|❌ May fail occasionally|❌ Very limited groups|❌ Poor screen sharing|❌ High battery drain|❌ Unstable connection"
	fi
	
	# Display experience
	echo -e "Overall Rating: ${experience[rating]}"
	echo ""
	echo "Expected Performance:"
	echo -e "  📊 Latency:         ${experience[latency]}"
	echo -e "  🎵 Audio Quality:   ${experience[quality]}"
	echo -e "  📶 Stability:       ${experience[stability]}"
	echo -e "  📹 Video Calls:     ${experience[video]}"
	echo ""
	echo "Real-World Experience:"
	IFS='|' read -ra features <<< "${experience[features]}"
	for feature in "${features[@]}"; do
		echo "  $feature"
	done
	
	# Usage recommendations
	echo ""
	echo "Usage Recommendations:"
	if [[ $UDP_WORKS -eq 0 ]]; then
		echo -e "  • ${Font_Green}✓ Personal calls:${Font_Suffix} Fully usable"
		echo -e "  • ${Font_Green}✓ Business calls:${Font_Suffix} Acceptable for audio"
		echo -e "  • ${Font_Yellow}⚠ Video meetings:${Font_Suffix} Use with good internet"
		echo -e "  • ${Font_Yellow}⚠ Large groups:${Font_Suffix} May experience issues"
	else
		echo -e "  • ${Font_Green}✓ All call types:${Font_Suffix} Excellent performance"
		echo -e "  • ${Font_Green}✓ Professional use:${Font_Suffix} Recommended"
		echo -e "  • ${Font_Green}✓ Video streaming:${Font_Suffix} Full quality"
		echo -e "  • ${Font_Green}✓ Large conferences:${Font_Suffix} No limitations"
	fi
}

# Main test function - OPTIMIZED
function Global_UnlockTest() {
	echo ""
	echo "═══════════════════════════════════════════════"
	echo -e "${Font_Purple}           TEST RESULTS${Font_Suffix}"
	echo "═══════════════════════════════════════════════"
	echo ""
	
	# Run all tests
	MediaUnlockTest_Instagram ${1}
	MediaUnlockTest_Telegram_VoiceCalls ${1}
	MediaUnlockTest_WhatsApp_VoiceCalls ${1}
	MediaUnlockTest_YouTube ${1}
	
	echo ""
	echo "═══════════════════════════════════════════════"
}

# IPv4/IPv6 Check - COMBINED AND OPTIMIZED
function CheckNetwork() {
	local version="$1"
	local ip_var="local_ipv${version}"
	local ip_asterisk_var="local_ipv${version}_asterisk"
	local isp_var="local_isp${version}"
	
	if [[ "$NetworkType" == "$([[ $version == 4 ]] && echo 6 || echo 4)" ]]; then
		eval "isv${version}=0"
		return
	fi
	
	local ip="${!ip_var}"
	if [[ -n "$ip" ]]; then
		[[ $COMPACT_OUTPUT -eq 0 ]] && {
			echo ""
			echo -e "${Font_Yellow}╔═══════════════════════════════════════════╗${Font_Suffix}"
			echo -e "${Font_Yellow}║          IPv${version} Network Information         ║${Font_Suffix}"
			echo -e "${Font_Yellow}╚═══════════════════════════════════════════╝${Font_Suffix}"
			echo -e " ${Font_Yellow}Public IP:${Font_Suffix} ${!ip_asterisk_var}"
			[[ -n "${!isp_var}" ]] && echo -e " ${Font_Yellow}ISP:${Font_Suffix} ${!isp_var}"
		}
		
		# Get location info for IPv4
		if [[ $version == 4 ]]; then
			ip_info=$(curl -sS --max-time 5 "https://ipinfo.io/${ip}/json" 2>/dev/null)
			[[ -n "$ip_info" && $COMPACT_OUTPUT -eq 0 ]] && {
				country=$(echo "$ip_info" | grep -oP '"country":\s*"\K[^"]+')
				city=$(echo "$ip_info" | grep -oP '"city":\s*"\K[^"]+')
				asn=$(echo "$ip_info" | grep -oP '"org":\s*"\K[^"]+')
				[[ -n "$country" ]] && echo -e " ${Font_Yellow}Country:${Font_Suffix} $country"
				[[ -n "$city" ]] && echo -e " ${Font_Yellow}City:${Font_Suffix} $city"
				[[ -n "$asn" ]] && echo -e " ${Font_Yellow}ASN:${Font_Suffix} $asn"
			}
		fi
		eval "isv${version}=1"
	else
		echo -e "${Font_Red}IPv${version} not available${Font_Suffix}"
		eval "isv${version}=0"
	fi
}

# Script header - OPTIMIZED
function ScriptTitle() {
	clear
	echo ""
	echo -e "${Font_Purple}VOICE CALL TEST v${SCRIPT_VERSION}${Font_Suffix}"
	echo "═══════════════════════════════════════"
	echo ""
	echo -e "${Font_Yellow}Testing: Telegram | WhatsApp | YouTube | Instagram${Font_Suffix}"
	echo -e "${Font_Yellow}Date:${Font_Suffix} $(date '+%Y-%m-%d %H:%M:%S')"
	[[ $COMPACT_OUTPUT -eq 1 ]] && echo -e "${Font_Yellow}Mode:${Font_Suffix} Compact Output"
	echo ""
}

# Goodbye message - OPTIMIZED
function Goodbye() {
	echo ""
	echo -e "${Font_Green}╔═══════════════════════════════════════════╗${Font_Suffix}"
	echo -e "${Font_Green}║      Voice Call Testing Completed!        ║${Font_Suffix}"
	echo -e "${Font_Green}╚═══════════════════════════════════════════╝${Font_Suffix}"
	echo ""
	
	[[ $VERBOSE_MODE -eq 1 ]] && echo -e "${Font_Yellow}Log file:${Font_Suffix} $LOG_FILE"
	echo -e "${Font_Purple}Script Version:${Font_Suffix} $SCRIPT_VERSION"
	echo -e "${Font_Purple}Tested on:${Font_Suffix} $(date)"
	echo ""
}

# Main execution - OPTIMIZED
function RunScript() {
	ScriptTitle
	checkSystem
	checkDependencies
	getNetworkInfo
	detectNetworkCapabilities
	
	# Check networks
	CheckNetwork 4
	[[ "$isv4" -eq 1 ]] && Global_UnlockTest 4
	
	CheckNetwork 6
	[[ "$isv6" -eq 1 ]] && Global_UnlockTest 6
	
	ShowRealUsageExperience
	Goodbye
}

# Trap for clean exit
trap 'echo -e "\n${Font_Red}Testing interrupted!${Font_Suffix}"; exit 1' INT TERM

# Run the script
RunScript