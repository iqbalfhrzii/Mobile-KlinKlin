import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import 'file_attachment_preview.dart';

/// Kartu pemutar video pengerjaan cleaner (Video Sebelum / Video Sesudah) yang
/// ditampilkan inline seperti elemen `<video controls>` pada halaman Web Audit Finance,
/// lengkap dengan tombol layar penuh & unduh lewat [FileAttachmentPreview].
class CleanerVideoCard extends StatefulWidget {
  final String label;
  final String videoUrl;
  final int ukuranBytes;

  const CleanerVideoCard({
    super.key,
    required this.label,
    required this.videoUrl,
    this.ukuranBytes = 0,
  });

  @override
  State<CleanerVideoCard> createState() => _CleanerVideoCardState();
}

class _CleanerVideoCardState extends State<CleanerVideoCard> {
  VideoPlayerController? _controller;
  bool _isInitializing = true;
  bool _hasError = false;
  bool _isMuted = false;

  late final String _fullUrl;

  @override
  void initState() {
    super.initState();
    _fullUrl = FileAttachmentPreview.getFullUrl(widget.videoUrl);
    _initController();
  }

  Future<void> _initController() async {
    if (_fullUrl.isEmpty) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = true;
        });
      }
      return;
    }

    try {
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(_fullUrl));
      _controller = ctrl;
      await ctrl.initialize();
      ctrl.addListener(_onPlayerUpdate);
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = true;
        });
      }
    }
  }

  void _onPlayerUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller?.removeListener(_onPlayerUpdate);
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (ctrl.value.isPlaying) {
      ctrl.pause();
    } else {
      if (ctrl.value.isCompleted) {
        ctrl.seekTo(Duration.zero);
      }
      ctrl.play();
    }
  }

  void _toggleMute() {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    setState(() {
      _isMuted = !_isMuted;
      ctrl.setVolume(_isMuted ? 0.0 : 1.0);
    });
  }

  void _openFullscreen() {
    _controller?.pause();
    FileAttachmentPreview.showPreview(
      context,
      filePath: _fullUrl,
      title: widget.label,
    );
  }

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds;
    final mins = totalSeconds ~/ 60;
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String? _formatUkuran() {
    if (widget.ukuranBytes <= 0) return null;
    final mb = widget.ukuranBytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    final kb = widget.ukuranBytes / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final ukuranLabel = _formatUkuran();
    final isBefore = widget.label.toLowerCase().contains('sebelum') || widget.label.toLowerCase().contains('mulai');
    final accentColor = isBefore ? const Color(0xFF1D4ED8) : const Color(0xFF047857);
    final badgeBg = isBefore ? const Color(0xFFEFF6FF) : const Color(0xFFECFDF5);
    final badgeBorder = isBefore ? const Color(0xFFBFDBFE) : const Color(0xFFA7F3D0);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: badgeBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.videocam_rounded, size: 13.5, color: accentColor),
                    const SizedBox(width: 5),
                    Text(
                      widget.label,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  ukuranLabel != null ? 'Opsional • $ukuranLabel' : 'Opsional',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ),
              InkWell(
                onTap: _openFullscreen,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.open_in_full_rounded, size: 12, color: Color(0xFF334155)),
                      const SizedBox(width: 3),
                      Text(
                        'Layar Penuh',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              height: 205,
              color: Colors.black,
              child: _isInitializing
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Memuat pratinjau video…',
                            style: GoogleFonts.inter(fontSize: 11, color: Colors.white70),
                          ),
                        ],
                      ),
                    )
                  : (_hasError || ctrl == null || !ctrl.value.isInitialized)
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 40),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                onPressed: _openFullscreen,
                                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                                label: Text(
                                  'Putar ${widget.label}',
                                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2563EB),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        )
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            GestureDetector(
                              onTap: _togglePlay,
                              behavior: HitTestBehavior.opaque,
                              child: Center(
                                child: AspectRatio(
                                  aspectRatio: ctrl.value.aspectRatio > 0 ? ctrl.value.aspectRatio : (16 / 9),
                                  child: VideoPlayer(ctrl),
                                ),
                              ),
                            ),
                            if (!ctrl.value.isPlaying)
                              GestureDetector(
                                onTap: _togglePlay,
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white54, width: 1.5),
                                  ),
                                  child: Icon(
                                    ctrl.value.isCompleted ? Icons.replay_rounded : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                              ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(10, 12, 8, 6),
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Colors.transparent, Colors.black87],
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    VideoProgressIndicator(
                                      ctrl,
                                      allowScrubbing: true,
                                      padding: const EdgeInsets.symmetric(vertical: 3),
                                      colors: const VideoProgressColors(
                                        playedColor: Color(0xFF3B82F6),
                                        bufferedColor: Colors.white38,
                                        backgroundColor: Colors.white24,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        InkWell(
                                          onTap: _togglePlay,
                                          child: Padding(
                                            padding: const EdgeInsets.all(3),
                                            child: Icon(
                                              ctrl.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                              color: Colors.white,
                                              size: 18,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${_formatDuration(ctrl.value.position)} / ${_formatDuration(ctrl.value.duration)}',
                                          style: GoogleFonts.inter(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const Spacer(),
                                        InkWell(
                                          onTap: _toggleMute,
                                          child: Padding(
                                            padding: const EdgeInsets.all(3),
                                            child: Icon(
                                              _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                                              color: Colors.white,
                                              size: 17,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: _openFullscreen,
                                          child: const Padding(
                                            padding: EdgeInsets.all(3),
                                            child: Icon(Icons.fullscreen_rounded, color: Colors.white, size: 19),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
