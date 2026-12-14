# MirrorLink

**Espelhamento de tela Android para Windows.**

O MirrorLink é um projeto experimental desenvolvido com Flutter, com o objetivo de permitir a transmissão e visualização da tela de dispositivos Android em computadores Windows.

## 🚀 Objetivo

Criar uma solução de espelhamento de tela simples e moderna, permitindo conectar dispositivos por meio de um código de pareamento ou QR Code.

## 🛠️ Tecnologias utilizadas

- Flutter e Dart
- Node.js
- WebSocket
- WebRTC
- Android MediaProjection

## 📚 Bibliotecas e dependências

### Flutter

As seguintes dependências são utilizadas no aplicativo:

| Biblioteca | Finalidade |
|---|---|
| `flutter_webrtc` | Comunicação WebRTC e transmissão de vídeo |
| `web_socket_channel` | Comunicação via WebSocket |
| `mobile_scanner` | Leitura de QR Codes |
| `qr_flutter` | Geração de QR Codes |
| `uuid` | Geração de identificadores únicos |
| `material_ui` | Componentes da interface |

### Node.js

No servidor, utilizamos:

| Biblioteca | Finalidade |
|---|---|
| `ws` | Comunicação por WebSocket |

## 💻 Pré-requisitos

Antes de executar o projeto, instale:

- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- [Android Studio](https://developer.android.com/studio)
- [Node.js](https://nodejs.org/)
- [Git](https://git-scm.com/)

## 📥 Como instalar

### 1. Clonar o repositório

```bash
git clone https://github.com/SEU-USUARIO/MirrorLink.git
```

Entre na pasta:

```bash
cd MirrorLink
```

### 2. Instalar as dependências Flutter

```bash
flutter pub get
```

### 3. Instalar as dependências do servidor

Entre na pasta do servidor:

```bash
cd server
```

Instale a biblioteca WebSocket:

```bash
npm install ws
```

### 4. Iniciar o servidor

```bash
node server.js
```

### 5. Executar o aplicativo

Em outro terminal, volte para a pasta principal:

```bash
cd ..
```

Para executar no Windows:

```bash
flutter run -d windows
```

Para executar no Android:

```bash
flutter run
```

## 📱 Plataformas

- **Android:** dispositivo transmissor.
- **Windows:** dispositivo receptor.

## ✨ Funcionalidades

- [x] Interface para Windows.
- [x] Interface para Android.
- [x] Pareamento por QR Code.
- [x] Comunicação inicial entre dispositivos via WebSocket.
- [ ] Captura da tela Android.
- [ ] Transmissão de vídeo via WebRTC.
- [ ] Exibição da tela transmitida no Windows.
- [ ] Conexão via Wi-Fi e internet.

## 📖 Desenvolvimento e aprendizado

O projeto foi desenvolvido com auxílio do ChatGPT, que participou da elaboração do código e da orientação técnica.

Minha participação envolveu acompanhar o desenvolvimento, aprender a estrutura do código, configurar o ambiente, executar comandos e compreender as tecnologias utilizadas.

O MirrorLink representa uma experiência prática de aprendizado em desenvolvimento mobile, redes e integração entre sistemas.

## 📌 Status

**Em desenvolvimento.**

Novas funcionalidades estão sendo implementadas e testadas gradualmente.

---

Desenvolvido como projeto de estudo e experimentação tecnológica.
