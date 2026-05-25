# 🖧 TACTICAL MESSENGER

![Project Header](https://img.shields.io/badge/STATUS-OPERATIONAL-success?style=for-the-badge&logo=opsgenie&color=00FF41)
![Platform](https://img.shields.io/badge/PLATFORM-ANDROID-00FF41?style=for-the-badge&logo=android)
![Version](https://img.shields.io/badge/VERSION-1.0.0-00FF41?style=for-the-badge)

**Tactical Messenger** is a decentralized, peer-to-peer (P2P) communication platform designed for off-grid operations. It utilizes a mesh networking architecture to allow communication without internet access, cellular signal, or centralized servers.

---

## ⚡ CORE CAPABILITIES

### 🛰️ Mesh Networking (P2P Forwarding)
Every device acts as a node in the network. If a target is out of range, the system automatically routes the message through intermediate "hop" devices, significantly extending the effective communication radius.

### 📶 Multi-Protocol Discovery
*   **mDNS / LAN**: Instant discovery of peers over local Wi-Fi and Ethernet.
*   **Nearby Connections**: Bluetooth-based discovery and high-speed Wi-Fi Direct data transfer for completely off-grid scenarios.
*   **Zero-Config**: Auto-handshake protocol ensures immediate link establishment upon proximity.

### 🛡️ Operational Interface
*   **CRT/Tactical UI**: Specialized military-grade interface designed for high readability in low-light conditions.
*   **Proximity Radar**: Real-time visual representation of detected signal sources.
*   **Persistent Storage**: Full local message history using encrypted SQLite databases.

---

## 🛠️ ARCHITECTURE

The system is built on a hybrid communication stack:
1.  **Transport Layer**: Concurrent WebSocket servers running on every device.
2.  **Discovery Layer**: mDNS (Bonsoir) + Google Nearby Connections API.
3.  **Mesh Layer**: Intelligent packet deduplication and reactive forwarding logic.
4.  **UI/UX**: Custom Flutter engine with low-latency rendering and scanline overlays.

---

## 🚦 QUICK START

### Prerequisites
*   Flutter SDK `^3.1.0`
*   Android Device (API 21+)
*   Bluetooth & Location Services enabled (for Discovery)

### Installation
1.  Clone the repository:
    ```bash
    git clone https://github.com/your-username/tactical-messenger.git
    ```
2.  Initialize environment:
    ```bash
    flutter pub get
    ```
3.  Deploy to device:
    ```bash
    flutter run --release
    ```

---

## 📜 LICENSE
Distributed under the MIT License. See `LICENSE` for more information.

---

> **WARNING**: THIS SYSTEM IS INTENDED FOR DECENTRALIZED COMMUNICATION. ENSURE COMPLIANCE WITH LOCAL WIRELESS TRANSMISSION REGULATIONS.

---
*Developed by Ghost Protocol Systems*
