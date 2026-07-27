import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../services/player_service.dart';
import '../models/lyric_model.dart';

class LyricsView extends StatefulWidget {
  const LyricsView({super.key});

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final ItemScrollController _itemScrollController = ItemScrollController();
  final ItemPositionsListener _itemPositionsListener = ItemPositionsListener.create();
  int _currentIndex = 0;
  bool _isUserScrolling = false;

  @override
  Widget build(BuildContext context) {
    final playerService = Provider.of<PlayerService>(context);
    final lyrics = playerService.lyrics;
    final position = playerService.audioPlayer.position;

    if (lyrics.isEmpty) {
      return Center(
        child: Text(
          'No lyrics available',
          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 16),
        ),
      );
    }

    // Check if lyrics are synced (if first timestamp is > 0 or if there are multiple timestamps)
    // Actually, static lyrics have all 0 timestamps.
    final isSynced = lyrics.any((l) => l.timestamp.inMilliseconds > 0);

    // Find current lyric index only if synced
    int newIndex = 0;
    if (isSynced) {
      for (int i = 0; i < lyrics.length; i++) {
        if (position >= lyrics[i].timestamp) {
          newIndex = i;
        } else {
          break;
        }
      }

      // Auto-scroll if index changed and user isn't scrolling
      if (newIndex != _currentIndex) {
        _currentIndex = newIndex;
        if (!_isUserScrolling) {
          _itemScrollController.scrollTo(
            index: _currentIndex,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: 0.5, // Center the active lyric
          );
        }
      }
    } else {
       // For static lyrics, we don't auto-scroll. 
       // We might want to reset index to 0 initially? 
       // But setState will rebuild this constantly.
       // We just don't update _currentIndex based on position.
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification) {
          _isUserScrolling = true;
        } else if (notification is ScrollEndNotification) {
          // Resume auto-scroll after a delay
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) setState(() => _isUserScrolling = false);
          });
        }
        return false;
      },
      child: ScrollablePositionedList.builder(
        itemCount: lyrics.length,
        itemScrollController: _itemScrollController,
        itemPositionsListener: _itemPositionsListener,
        padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 20),
        itemBuilder: (context, index) {
          final lyric = lyrics[index];
          final isActive = isSynced ? index == _currentIndex : true; // All active if static (or just normal style)
          
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: isSynced ? (isActive ? 24 : 18) : 18, // Uniform size for static
                fontWeight: isSynced ? (isActive ? FontWeight.bold : FontWeight.normal) : FontWeight.w500,
                color: isSynced 
                    ? (isActive ? Colors.white : Colors.white.withOpacity(0.4)) 
                    : Colors.white.withOpacity(0.9), // Uniform color for static
                height: 1.5,
              ),
              child: Text(
                lyric.text,
                textAlign: TextAlign.center,
              ),
            ),
          );
        },
      ),
    );
  }
}
