import 'package:flutter/material.dart';

class AudioVisualizer extends StatelessWidget {
  final bool isPlaying;
  final int barCount;
  final Color color;

  const AudioVisualizer({
    super.key,
    required this.isPlaying,
    this.barCount = 5,
    this.color = const Color(0xFF1DB954), // Spotify Green
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(barCount, (index) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.0),
          child: _VisualizerBar(
            isPlaying: isPlaying,
            color: color,
            duration: Duration(milliseconds: 400 + (index * 100) % 600), // Varied duration
            maxHeight: 20.0 + (index * 5) % 15, // Varied height
          ),
        );
      }),
    );
  }
}

class _VisualizerBar extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final Duration duration;
  final double maxHeight;

  const _VisualizerBar({
    required this.isPlaying,
    required this.color,
    required this.duration,
    required this.maxHeight,
  });

  @override
  State<_VisualizerBar> createState() => _VisualizerBarState();
}

class _VisualizerBarState extends State<_VisualizerBar> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _animation = Tween<double>(begin: 4.0, end: widget.maxHeight).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _controller.reverse();
      } else if (status == AnimationStatus.dismissed) {
        _controller.forward();
      }
    });

    if (widget.isPlaying) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(_VisualizerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _controller.forward();
      } else {
        _controller.stop();
        // Optional: Reset to min height
        // _controller.animateTo(0); 
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: 4,
          height: widget.isPlaying ? _animation.value : 4.0, // Collapse when paused
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      },
    );
  }
}
