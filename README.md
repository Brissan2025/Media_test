# Media Test - Voice Call Testing Script 🔊

[![Version](https://img.shields.io/badge/version-5.1-blue.svg)](https://github.com/Brissan2025/media_test)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Linux-lightgrey.svg)](https://www.linux.org/)
[![Bash](https://img.shields.io/badge/bash-4.0%2B-orange.svg)](https://www.gnu.org/software/bash/)

A comprehensive network testing tool that evaluates voice/video call capabilities for popular messaging platforms and streaming services.

## 🚀 Quick Start

```bash
# Download and run
curl -O https://raw.githubusercontent.com/Brissan2025/media_test/main/voice_test_optimized.sh
chmod +x voice_test_optimized.sh
./voice_test_optimized.sh
```

## 📋 What It Does

This script tests your network's ability to make voice/video calls through various platforms by checking:

- **Network Infrastructure**: TCP/UDP connectivity, STUN servers, DNS resolution
- **Platform Availability**: WhatsApp, Telegram, Instagram, YouTube
- **Call Quality Prediction**: Latency, audio quality, connection stability
- **Real Usage Experience**: Expected performance for different use cases

## 🎯 Features

- ✅ Tests 4 major platforms (WhatsApp, Telegram, Instagram, YouTube)
- ✅ Evaluates P2P vs relay connection capabilities
- ✅ Predicts call quality and latency
- ✅ Provides real-world usage recommendations
- ✅ Works with proxies and VPNs
- ✅ IPv4 and IPv6 support
- ✅ Compact and verbose output modes

## 📊 Sample Output

```
VOICE CALL TEST v5.1 Optimized
═══════════════════════════════════════

[Network Check]
TCP:OK UDP:Limited STUN:Blocked DNS:OK

═══ Service Tests (IPv4) ═══
Instagram Audio: Yes (4/6)
Telegram Calls: Yes (3/4) - TCP relay
WhatsApp Calls: Yes (3/4) - TCP relay  
YouTube Access: Yes (3/3)

═══ Call Quality Assessment ═══
⭐⭐⭐⭐ Good | Latency: +100-200ms | Quality: 7/10
✓ Reliable calls | ⚠ 2-3s setup delay | ⚠ 20-30 max group
```

## 🛠️ Installation

### Requirements

- Linux/Unix system (Ubuntu, Debian, CentOS, MacOS, Termux)
- Bash 4.0+
- curl
- Basic networking tools (ping, nslookup/dig)

### Optional Dependencies

```bash
# For full functionality
apt install netcat-openbsd  # For UDP tests
apt install dnsutils        # For DNS tests
```

## 💻 Usage

### Basic Usage

```bash
./voice_test_optimized.sh              # Standard test
```

### Advanced Options

```bash
./voice_test_optimized.sh -q           # Quick mode (fewer tests)
./voice_test_optimized.sh -c           # Compact output
./voice_test_optimized.sh -v           # Verbose mode (debugging)
./voice_test_optimized.sh -M 4         # IPv4 only
./voice_test_optimized.sh -M 6         # IPv6 only
./voice_test_optimized.sh -P proxy:port # Use proxy
./voice_test_optimized.sh -I eth0      # Specific interface
```

### Command Line Options

| Option | Description |
|--------|-------------|
| `-q` | Quick mode - runs fewer tests |
| `-c` | Compact output - minimal display |
| `-v` | Verbose mode - detailed logging |
| `-M 4/6` | Force IPv4 or IPv6 |
| `-P proxy` | Use proxy server |
| `-I interface` | Use specific network interface |
| `-h` | Show help message |

## 🔍 What Gets Tested

### Network Infrastructure
- **TCP Connectivity**: Basic internet access
- **UDP Protocol**: Required for quality calls
- **STUN Servers**: Enables P2P connections
- **DNS Resolution**: Domain name lookups

### Platform Tests

#### WhatsApp Voice Calls
- Web WhatsApp availability
- Voice TCP ports (443, 5222, 5223)
- Media servers connectivity
- UDP voice ports (3478, 45395)
- Additional voice ports

#### Telegram Voice Calls
- Web Telegram access
- TCP fallback ports (443, 80, 5222)
- MTProto servers
- UDP voice capability

#### Instagram Licensed Audio
- Tests multiple videos for audio licensing
- Checks regional restrictions
- Validates media playback

#### YouTube Access
- Main site availability
- CDN connectivity
- Video playback
- Download API
- Bandwidth estimation

## 📈 Understanding Results

### Connection Quality Ratings

| Rating | Meaning | Expected Experience |
|--------|---------|-------------------|
| ⭐⭐⭐⭐⭐ Premium | P2P enabled, all features work | Perfect quality, instant setup |
| ⭐⭐⭐⭐ Good | TCP relay only | Reliable, slight delays |
| ⭐⭐⭐ Fair | Limited connectivity | Basic functionality |
| ⭐⭐ Basic | Severe limitations | May not work properly |

### Network Modes

**Optimal (P2P)**
- Direct peer-to-peer connections
- Lowest latency (0-50ms)
- Best quality
- Minimal battery usage

**Limited (TCP Relay)**
- Connections through relay servers
- Higher latency (+100-200ms)
- Good quality, some compression
- Increased battery usage (+20-30%)

**Severely Limited**
- Major restrictions
- Very high latency (+200-500ms)
- Poor quality
- Unstable connections

## 🌍 Use Cases

- **Network Testing**: Evaluate corporate/home network capabilities
- **VPN Testing**: Verify VPN functionality for calls
- **Regional Checks**: Identify geo-blocked services
- **Troubleshooting**: Diagnose call quality issues
- **Pre-deployment**: Test before important calls

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- Instagram API research for audio detection
- Community contributions for platform testing
- Network infrastructure testing methodologies

## ⚠️ Disclaimer

This tool is for network testing purposes only. Use responsibly and in accordance with all applicable laws and terms of service of the tested platforms.

## 📞 Support

- **Issues**: [GitHub Issues](https://github.com/Brissan2025/media_test/issues)
- **Discussions**: [GitHub Discussions](https://github.com/Brissan2025/media_test/discussions)

## 🔄 Version History

- **v5.1** - Optimized code, added compact mode
- **v5.0** - Initial comprehensive version
- **v4.x** - Legacy versions

## 📁 Repository Structure

```
media_test/
├── README.md
├── voice_test_optimized.sh   # Main script (v5.1)
├── voice_test.sh             # Original version (v5.0)
└── LICENSE
```

---

Made with ❤️ for better network connectivity testing
