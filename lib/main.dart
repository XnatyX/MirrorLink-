import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_background/flutter_background.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const serverUrl = 'ws://127.0.0.1:8080';

// O vídeo vai direto do celular para o PC: os dois na mesma rede Wi-Fi.
const rtcConfig = <String, dynamic>{
  'iceServers': [
    {'urls': 'stun:stun.l.google.com:19302'},
  ],
  'sdpSemantics': 'unified-plan',
};

RTCIceCandidate candidateFrom(Map<String, dynamic> data) => RTCIceCandidate(
      data['candidate'] as String?,
      data['sdpMid'] as String?,
      data['sdpMLineIndex'] as int?,
    );

// ==========================================
// DESIGN SYSTEM
// ==========================================

abstract final class AppColors {
  static const background = Color(0xFF080C19);
  static const backgroundTop = Color(0xFF151238);
  static const surface = Color(0xFF121829);
  static const surfaceHigh = Color(0xFF1A2138);
  static const border = Color(0x1AFFFFFF);
  static const primary = Color(0xFF7658F5);
  static const primaryLight = Color(0xFFAC96FF);
  static const success = Color(0xFF3DDC97);
  static const warning = Color(0xFFFFB454);
  static const textMuted = Color(0xFF9AA3BD);
}

const brandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF8E6BFF), Color(0xFF5B46E0)],
);

void main() {
  runApp(const MirrorLinkApp());
}

class MirrorLinkApp extends StatelessWidget {
  const MirrorLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.dark,
    ).copyWith(surface: AppColors.surface);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MirrorLink',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: AppColors.background,
      ),
      home: Platform.isAndroid
          ? const MobileDashboard()
          : const DesktopDashboard(),
    );
  }
}

// ==========================================
// COMPONENTES COMPARTILHADOS
// ==========================================

class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-0.8, -1),
          radius: 1.4,
          colors: [AppColors.backgroundTop, AppColors.background],
        ),
      ),
      child: SizedBox.expand(child: child),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 30,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }
}

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            gradient: brandGradient,
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(
            Icons.screen_share_rounded,
            color: Colors.white,
            size: 23,
          ),
        ),
        const SizedBox(width: 12),
        const Text(
          'MirrorLink',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, required this.paired});

  final String status;
  final bool paired;

  @override
  Widget build(BuildContext context) {
    final color = paired ? AppColors.success : AppColors.warning;

    return Semantics(
      liveRegion: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, color: color, size: 9),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                status,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ícone central com anéis que pulsam enquanto aguarda o pareamento.
class PulseIcon extends StatefulWidget {
  const PulseIcon({
    super.key,
    required this.icon,
    required this.paired,
    this.size = 200,
  });

  final IconData icon;
  final bool paired;
  final double size;

  @override
  State<PulseIcon> createState() => _PulseIconState();
}

class _PulseIconState extends State<PulseIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.paired ? AppColors.success : AppColors.primary;

    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  for (final offset in const [0.0, 0.5])
                    _ring(color, (controller.value + offset) % 1),
                ],
              );
            },
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: widget.size * 0.54,
            height: widget.size * 0.54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceHigh,
              border: Border.all(color: color.withValues(alpha: 0.6), width: 2),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  blurRadius: 32,
                ),
              ],
            ),
            child: Icon(
              widget.icon,
              size: widget.size * 0.26,
              color: widget.paired ? AppColors.success : AppColors.primaryLight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ring(Color color, double t) {
    final diameter = widget.size * (0.54 + 0.46 * t);

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.4 * (1 - t))),
      ),
    );
  }
}

class StepItem extends StatelessWidget {
  const StepItem({super.key, required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: AppColors.primary.withValues(alpha: 0.2),
          child: Text(
            '$number',
            style: const TextStyle(
              color: AppColors.primaryLight,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

// ==========================================
// WINDOWS - RECEPTOR
// ==========================================

class DesktopDashboard extends StatefulWidget {
  const DesktopDashboard({super.key});

  @override
  State<DesktopDashboard> createState() => _DesktopDashboardState();
}

class _DesktopDashboardState extends State<DesktopDashboard> {
  final String pairingCode =
      const Uuid().v4().substring(0, 8).toUpperCase();

  WebSocketChannel? channel;
  String status = 'Conectando ao servidor...';
  bool paired = false;

  final RTCVideoRenderer videoRenderer = RTCVideoRenderer();
  late final Future<void> rendererReady = videoRenderer.initialize();
  RTCPeerConnection? peer;
  final List<RTCIceCandidate> pendingCandidates = [];
  bool remoteReady = false;
  bool streaming = false;
  // Processa as mensagens uma de cada vez, na ordem de chegada.
  Future<void> queue = Future.value();

  @override
  void initState() {
    super.initState();
    connectToServer();
  }

  void connectToServer() {
    channel = WebSocketChannel.connect(Uri.parse(serverUrl));

    channel!.stream.listen(
      (message) {
        final data = jsonDecode(message.toString()) as Map<String, dynamic>;
        queue = queue.then((_) => handleMessage(data)).catchError((error) {
          debugPrint('Erro no WebRTC (Windows): $error');
          if (mounted) setState(() => status = 'Erro na transmissão');
        });
      },
      onError: (_) {
        if (mounted) setState(() => status = 'Servidor indisponível');
      },
      onDone: () {
        if (mounted) {
          setState(() {
            paired = false;
            status = 'Conexão com o servidor encerrada';
          });
        }
      },
    );

    send({'type': 'create', 'code': pairingCode});
  }

  void send(Map<String, dynamic> data) {
    channel?.sink.add(jsonEncode(data));
  }

  Future<void> handleMessage(Map<String, dynamic> data) async {
    if (!mounted) return;

    switch (data['type']) {
      case 'created':
        setState(() => status = 'Aguardando celular');
      case 'peer_joined':
        setState(() {
          paired = true;
          status = 'Dispositivo pareado!';
        });
      case 'offer':
        await acceptOffer(data);
      case 'candidate':
        final candidate = candidateFrom(data);
        if (remoteReady) {
          await peer?.addCandidate(candidate);
        } else {
          pendingCandidates.add(candidate);
        }
      case 'stop':
        await stopReceiving();
        if (mounted) setState(() => status = 'Dispositivo pareado!');
      case 'peer_left':
        await stopReceiving();
        if (mounted) {
          setState(() {
            paired = false;
            status = 'Celular desconectado';
          });
        }
      case 'error':
        setState(() => status = data['message'] as String);
    }
  }

  Future<void> acceptOffer(Map<String, dynamic> data) async {
    await rendererReady;
    await stopReceiving(keepCandidates: true);

    final connection = await createPeerConnection(rtcConfig);
    peer = connection;

    connection.onIceCandidate = (candidate) {
      send({'type': 'candidate', ...candidate.toMap()});
    };
    connection.onTrack = (event) {
      if (!mounted || event.streams.isEmpty) return;
      setState(() {
        videoRenderer.srcObject = event.streams.first;
        streaming = true;
        status = 'Espelhando';
      });
    };
    connection.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed &&
          mounted) {
        setState(() => status = 'Falha no vídeo: use a mesma rede Wi-Fi');
      }
    };

    await connection.setRemoteDescription(
      RTCSessionDescription(data['sdp'] as String, 'offer'),
    );
    remoteReady = true;
    for (final candidate in pendingCandidates) {
      await connection.addCandidate(candidate);
    }
    pendingCandidates.clear();

    final answer = await connection.createAnswer();
    await connection.setLocalDescription(answer);
    send({'type': 'answer', 'sdp': answer.sdp});
  }

  Future<void> stopReceiving({bool keepCandidates = false}) async {
    final connection = peer;
    peer = null;
    remoteReady = false;
    if (!keepCandidates) pendingCandidates.clear();

    if (streaming && mounted) {
      setState(() {
        videoRenderer.srcObject = null;
        streaming = false;
      });
    }
    await connection?.close();
  }

  @override
  void dispose() {
    channel?.sink.close();
    peer?.close();
    if (videoRenderer.textureId != null) videoRenderer.srcObject = null;
    videoRenderer.dispose();
    super.dispose();
  }

  Future<void> copyCode() async {
    await Clipboard.setData(ClipboardData(text: pairingCode));
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Código copiado'),
        behavior: SnackBarBehavior.floating,
        width: 220,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const BrandLogo(),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: StatusPill(status: status, paired: paired),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                const Text(
                  'Espelhamento de tela',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Conecte seu Android e visualize a tela '
                  'diretamente neste computador.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 15),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // Janela estreita: painéis empilhados com rolagem.
                      if (constraints.maxWidth < 760) {
                        return SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Panel(child: _pairingContent()),
                              const SizedBox(height: 20),
                              Panel(
                                child: streaming
                                    ? SizedBox(height: 560, child: _videoView())
                                    : _previewContent(),
                              ),
                            ],
                          ),
                        );
                      }

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Panel(
                              padding: EdgeInsets.all(streaming ? 12 : 24),
                              child: streaming
                                  ? _videoView()
                                  : Center(
                                      child: SingleChildScrollView(
                                        child: _previewContent(),
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 22),
                          SizedBox(
                            width: 320,
                            child: Panel(
                              child: Center(
                                child: SingleChildScrollView(
                                  child: _pairingContent(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _videoView() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: Colors.black,
        child: RTCVideoView(
          videoRenderer,
          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitContain,
        ),
      ),
    );
  }

  Widget _previewContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PulseIcon(
          icon: paired
              ? Icons.cast_connected_rounded
              : Icons.smartphone_rounded,
          paired: paired,
        ),
        const SizedBox(height: 18),
        Text(
          paired ? 'Dispositivo pareado' : 'Nenhum dispositivo conectado',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          paired
              ? 'O celular está conectado ao servidor.'
              : 'A tela do seu celular aparecerá aqui.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted),
        ),
        const SizedBox(height: 32),
        const Wrap(
          alignment: WrapAlignment.center,
          spacing: 26,
          runSpacing: 14,
          children: [
            StepItem(number: 1, text: 'Abra o app no celular'),
            StepItem(number: 2, text: 'Toque em Escanear QR Code'),
            StepItem(number: 3, text: 'Aponte para este código'),
          ],
        ),
      ],
    );
  }

  Widget _pairingContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Emparelhar dispositivo',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.35),
                blurRadius: 36,
              ),
            ],
          ),
          child: QrImageView(
            data: 'mirrorlink://pair/$pairingCode',
            version: QrVersions.auto,
            size: 180,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: AppColors.background,
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: AppColors.background,
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'CÓDIGO DE CONEXÃO',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
          decoration: BoxDecoration(
            color: AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SelectableText(
                    pairingCode,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3,
                      color: AppColors.primaryLight,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Copiar código',
                onPressed: copyCode,
                icon: const Icon(Icons.copy_rounded, size: 19),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'MirrorLink • Versão 1.0',
          style: TextStyle(color: Colors.white38, fontSize: 11),
        ),
      ],
    );
  }
}

// ==========================================
// ANDROID - TRANSMISSOR
// ==========================================

class MobileDashboard extends StatefulWidget {
  const MobileDashboard({super.key});

  @override
  State<MobileDashboard> createState() => _MobileDashboardState();
}

class _MobileDashboardState extends State<MobileDashboard> {
  String? pairingCode;
  WebSocketChannel? channel;
  String status = 'Aguardando conexão';
  bool paired = false;

  RTCPeerConnection? peer;
  MediaStream? screenStream;
  final List<RTCIceCandidate> pendingCandidates = [];
  bool remoteReady = false;
  bool sharing = false;
  bool busy = false;
  Future<void> queue = Future.value();

  Future<void> scanQrCode() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const QrScannerPage(),
      ),
    );

    if (!mounted || result == null) return;

    setState(() {
      pairingCode = result;
      status = 'Conectando ao computador...';
      paired = false;
    });

    connectToServer(result);
  }

  void connectToServer(String code) {
    channel?.sink.close();
    final current = WebSocketChannel.connect(Uri.parse(serverUrl));
    channel = current;

    current.stream.listen(
      (message) {
        if (channel != current) return;
        final data = jsonDecode(message.toString()) as Map<String, dynamic>;
        queue = queue.then((_) => handleMessage(data)).catchError((error) {
          debugPrint('Erro no WebRTC (Android): $error');
          if (mounted) setState(() => status = 'Erro na transmissão');
        });
      },
      onError: (_) {
        if (channel == current && mounted) {
          setState(() => status = 'Erro na conexão USB');
        }
      },
      onDone: () {
        if (channel != current || !mounted) return;
        stopSharing();
        setState(() {
          paired = false;
          status = 'Conexão encerrada';
        });
      },
    );

    send({'type': 'join', 'code': code});
  }

  void send(Map<String, dynamic> data) {
    channel?.sink.add(jsonEncode(data));
  }

  Future<void> handleMessage(Map<String, dynamic> data) async {
    if (!mounted) return;

    switch (data['type']) {
      case 'peer_joined':
        setState(() {
          paired = true;
          status = 'Dispositivo pareado!';
        });
      case 'answer':
        final connection = peer;
        if (connection == null) return;
        await connection.setRemoteDescription(
          RTCSessionDescription(data['sdp'] as String, 'answer'),
        );
        remoteReady = true;
        for (final candidate in pendingCandidates) {
          await connection.addCandidate(candidate);
        }
        pendingCandidates.clear();
      case 'candidate':
        final candidate = candidateFrom(data);
        if (remoteReady) {
          await peer?.addCandidate(candidate);
        } else {
          pendingCandidates.add(candidate);
        }
      case 'peer_left':
        await stopSharing();
        if (mounted) {
          setState(() {
            paired = false;
            status = 'Computador desconectado';
          });
        }
      case 'error':
        setState(() => status = data['message'] as String);
    }
  }

  Future<void> startSharing() async {
    if (busy || sharing) return;
    setState(() {
      busy = true;
      status = 'Solicitando permissão...';
    });

    try {
      // Ordem exigida pelo Android 14+: permissão, serviço, captura.
      if (!await Helper.requestCapturePermission()) {
        throw Exception('Permissão de captura negada');
      }

      const androidConfig = FlutterBackgroundAndroidConfig(
        notificationTitle: 'MirrorLink',
        notificationText: 'Espelhando a tela do celular',
        notificationIcon:
            AndroidResource(name: 'ic_launcher', defType: 'mipmap'),
        shouldRequestBatteryOptimizationsOff: false,
      );
      if (!await FlutterBackground.initialize(androidConfig: androidConfig) ||
          !await FlutterBackground.enableBackgroundExecution()) {
        throw Exception('Não foi possível iniciar o serviço de captura');
      }

      final stream = await navigator.mediaDevices.getDisplayMedia({
        'video': true,
        'audio': false,
      });
      screenStream = stream;

      final connection = await createPeerConnection(rtcConfig);
      peer = connection;
      connection.onIceCandidate = (candidate) {
        send({'type': 'candidate', ...candidate.toMap()});
      };
      connection.onConnectionState = (state) {
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed &&
            mounted) {
          setState(() => status = 'Falha no vídeo: use a mesma rede Wi-Fi');
        }
      };

      for (final track in stream.getVideoTracks()) {
        track.onEnded = () => stopSharing();
        await connection.addTrack(track, stream);
      }

      final offer = await connection.createOffer();
      await connection.setLocalDescription(offer);
      send({'type': 'offer', 'sdp': offer.sdp});

      if (mounted) {
        setState(() {
          sharing = true;
          status = 'Espelhando a tela';
        });
      }
    } catch (error) {
      debugPrint('Falha ao espelhar: $error');
      await stopSharing();
      if (mounted) setState(() => status = 'Não foi possível espelhar');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stopSharing() async {
    final connection = peer;
    final stream = screenStream;
    peer = null;
    screenStream = null;
    remoteReady = false;
    pendingCandidates.clear();

    if (connection != null) send({'type': 'stop'});
    if (mounted && sharing) {
      setState(() {
        sharing = false;
        status = 'Dispositivo pareado!';
      });
    }

    for (final track in stream?.getTracks() ?? <MediaStreamTrack>[]) {
      await track.stop();
    }
    await stream?.dispose();
    await connection?.close();

    if (FlutterBackground.isBackgroundExecutionEnabled) {
      await FlutterBackground.disableBackgroundExecution();
    }
  }

  @override
  void dispose() {
    sharing = false; // evita setState durante o dispose
    stopSharing();
    channel?.sink.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Rola em telas pequenas ou em modo paisagem.
              return SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 48,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: BrandLogo()),
                      _content(),
                      _actions(),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _content() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          PulseIcon(
            icon: paired
                ? Icons.cast_connected_rounded
                : Icons.phone_android_rounded,
            paired: paired,
            size: 210,
          ),
          const SizedBox(height: 24),
          Text(
            paired ? 'Tudo conectado' : 'Conectar ao computador',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 14),
          StatusPill(status: status, paired: paired),
          if (pairingCode != null) ...[
            const SizedBox(height: 20),
            SelectableText(
              pairingCode!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 23,
                letterSpacing: 3,
                color: AppColors.primaryLight,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _actions() {
    return Column(
      children: [
        if (!paired) ...[
          const Text(
            'Abra o MirrorLink no computador e '
            'escaneie o QR Code exibido.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted, height: 1.4),
          ),
          const SizedBox(height: 20),
        ],
        SizedBox(
          width: double.infinity,
          height: 58,
          child: FilledButton.icon(
            onPressed: busy
                ? null
                : !paired
                    ? scanQrCode
                    : sharing
                        ? stopSharing
                        : startSharing,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: Icon(
              !paired
                  ? Icons.qr_code_scanner
                  : sharing
                      ? Icons.stop_screen_share_rounded
                      : Icons.screen_share_rounded,
            ),
            label: Text(
              !paired
                  ? 'Escanear QR Code'
                  : sharing
                      ? 'Parar espelhamento'
                      : 'Espelhar minha tela',
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'MirrorLink Mobile • Versão 1.0',
          style: TextStyle(color: Colors.white38, fontSize: 12),
        ),
      ],
    );
  }
}

// ==========================================
// LEITOR DE QR CODE
// ==========================================

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage>
    with SingleTickerProviderStateMixin {
  bool scanned = false;

  late final AnimationController scanLine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    scanLine.dispose();
    super.dispose();
  }

  void onDetect(BarcodeCapture capture) {
    if (scanned) return;

    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;

      if (value != null &&
          value.startsWith('mirrorlink://pair/')) {
        final code = value.replaceFirst(
          'mirrorlink://pair/',
          '',
        );

        setState(() {
          scanned = true;
        });

        HapticFeedback.mediumImpact();
        Navigator.pop(context, code);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Escanear computador'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(onDetect: onDetect),
          CustomPaint(painter: ScannerOverlayPainter(scanLine)),
          const Positioned(
            bottom: 48,
            left: 24,
            right: 24,
            child: SafeArea(
              child: Panel(
                padding: EdgeInsets.all(18),
                child: Text(
                  'Posicione o QR Code do computador dentro da moldura.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Escurece a câmera fora da área de leitura e desenha cantos e linha.
class ScannerOverlayPainter extends CustomPainter {
  ScannerOverlayPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final side = (size.shortestSide * 0.68)
    .clamp(180.0, 300.0)
    .toDouble();
    final frame = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );

    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(frame, const Radius.circular(24)));
    canvas.drawPath(mask, Paint()..color = const Color(0xA6000000));

    final corner = Paint()
      ..color = AppColors.primaryLight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    const length = 36.0;
    const radius = Radius.circular(24);

    final corners = Path()
      // superior esquerdo
      ..moveTo(frame.left, frame.top + length)
      ..lineTo(frame.left, frame.top + 24)
      ..arcToPoint(Offset(frame.left + 24, frame.top), radius: radius)
      ..lineTo(frame.left + length, frame.top)
      // superior direito
      ..moveTo(frame.right - length, frame.top)
      ..lineTo(frame.right - 24, frame.top)
      ..arcToPoint(Offset(frame.right, frame.top + 24), radius: radius)
      ..lineTo(frame.right, frame.top + length)
      // inferior direito
      ..moveTo(frame.right, frame.bottom - length)
      ..lineTo(frame.right, frame.bottom - 24)
      ..arcToPoint(Offset(frame.right - 24, frame.bottom), radius: radius)
      ..lineTo(frame.right - length, frame.bottom)
      // inferior esquerdo
      ..moveTo(frame.left + length, frame.bottom)
      ..lineTo(frame.left + 24, frame.bottom)
      ..arcToPoint(Offset(frame.left, frame.bottom - 24), radius: radius)
      ..lineTo(frame.left, frame.bottom - length);
    canvas.drawPath(corners, corner);

    final y = frame.top + 18 + (frame.height - 36) * animation.value;
    canvas.drawLine(
      Offset(frame.left + 18, y),
      Offset(frame.right - 18, y),
      Paint()
        ..color = AppColors.primary
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(ScannerOverlayPainter oldDelegate) =>
      oldDelegate.animation != animation;
}