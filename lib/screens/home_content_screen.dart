import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/player_service.dart';
import '../providers/spotify_provider.dart';
import '../screens/now_playing_screen.dart';
import 'playlist_detail_screen.dart';
import '../screens/settings_screen.dart';
import '../widgets/premium_toast.dart';
import '../widgets/skeleton_loader.dart';

class HomeContentScreen extends StatelessWidget {
  const HomeContentScreen({super.key});

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Consumer<SpotifyProvider>(
        builder: (context, spotifyProvider, child) {
          if (spotifyProvider.isLoading && spotifyProvider.sections.isEmpty) {
            return _buildSkeletonLoading(context);
          }

          if (spotifyProvider.sections.isEmpty) {
            return _buildErrorState(context, spotifyProvider);
          }

          final sectionKeys = spotifyProvider.sections.keys.toList();
          final newReleases = spotifyProvider.sections['New Releases'] ?? [];
          // Use the first section for Quick Access if available, or just mix some items
          final quickAccessItems = sectionKeys.isNotEmpty 
              ? spotifyProvider.sections[sectionKeys[0]]!.take(6).toList() 
              : <Map<String, dynamic>>[];

          return RefreshIndicator(
            onRefresh: () => spotifyProvider.loadHomeSections(),
            backgroundColor: Colors.grey[900],
            color: Colors.white,
            child: CustomScrollView(
              slivers: [
                // Floating App Bar
                SliverAppBar(
                  backgroundColor: Colors.black.withOpacity(0.8),
                  floating: true,
                  elevation: 0,
                  title: Text(
                    _getGreeting(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                    ),
                  ),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.settings, color: Colors.white),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const SettingsScreen()),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ),

                // Quick Access Grid (2x3)
                if (quickAccessItems.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: GridView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 3, // Wide, short cards
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: quickAccessItems.length,
                        itemBuilder: (context, index) {
                          return _buildQuickAccessCard(context, quickAccessItems[index]);
                        },
                      ),
                    ),
                  ),

                // Hero Carousel (New Releases)
                if (newReleases.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  SliverToBoxAdapter(
                    child: _buildHeroCarousel(context, newReleases),
                  ),
                ],

                // All Other Sections (Horizontal)
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final title = sectionKeys[index];
                      // Skip New Releases (Hero) and Recommended (Vertical)
                      if (title == 'New Releases' || title == 'Recommended For You') return const SizedBox.shrink();
                      
                      final items = spotifyProvider.sections[title]!;
                      return _buildSection(context, title, items);
                    },
                    childCount: sectionKeys.length,
                  ),
                ),

                // Recommended For You Section (Vertical)
                if (spotifyProvider.sections.containsKey('Recommended For You')) ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.auto_awesome, color: Color(0xFF1DB954), size: 24),
                              SizedBox(width: 8),
                              Text(
                                'Recommended For You',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () {
                              final items = spotifyProvider.sections['Recommended For You']!;
                              if (items.isNotEmpty) {
                                Provider.of<PlayerService>(context, listen: false).playQueue(items, 0);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => NowPlayingScreen(track: items[0]),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.play_circle_fill, color: Color(0xFF1DB954), size: 32),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final items = spotifyProvider.sections['Recommended For You']!;
                        final item = items[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CachedNetworkImage(
                              imageUrl: item['image'] ?? '',
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(color: Colors.grey[900]),
                            ),
                          ),
                          title: Text(
                            item['name'] ?? '',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            item['artist'] ?? '',
                            style: TextStyle(color: Colors.grey[400], fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.more_vert, color: Colors.grey),
                          onTap: () => _handleItemTap(context, item, false),
                        );
                      },
                      childCount: spotifyProvider.sections['Recommended For You']?.length ?? 0,
                    ),
                  ),
                ],

                // Bottom Padding for Mini Player
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickAccessCard(BuildContext context, Map<String, dynamic> item) {
    return GestureDetector(
      onTap: () => _handleItemTap(context, item, false),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                bottomLeft: Radius.circular(4),
              ),
              child: CachedNetworkImage(
                imageUrl: item['image'] ?? '',
                width: 56, // Matches height roughly
                height: double.infinity,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(color: Colors.grey[800]),
                errorWidget: (context, url, error) => const Icon(Icons.music_note, color: Colors.grey),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: Text(
                  item['name'] ?? 'Unknown',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCarousel(BuildContext context, List<Map<String, dynamic>> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Text(
            'New Releases',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return GestureDetector(
                onTap: () => _handleItemTap(context, item, true),
                child: Container(
                  width: 160,
                  margin: const EdgeInsets.only(right: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.4),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: item['image'] ?? '',
                              fit: BoxFit.cover,
                              width: double.infinity,
                              placeholder: (context, url) => Container(color: Colors.grey[850]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item['name'] ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        item['artist'] ?? '',
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSection(BuildContext context, String title, List<Map<String, dynamic>> items) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        SizedBox(
          height: 180,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return GestureDetector(
                onTap: () => _handleItemTap(context, item, false),
                child: Container(
                  width: 130,
                  margin: const EdgeInsets.only(right: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.white.withOpacity(0.1),
                                Colors.white.withOpacity(0.05),
                              ],
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CachedNetworkImage(
                              imageUrl: item['image'] ?? '',
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(color: Colors.grey[900]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item['name'] ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        item['artist'] ?? '',
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _handleItemTap(BuildContext context, Map<String, dynamic> item, bool isAlbum) {
    final playerService = Provider.of<PlayerService>(context, listen: false);
    
    if (isAlbum) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PlaylistDetailScreen(playlist: item),
        ),
      );
    } else {
      try {
        // Create a mini-queue of just this item for now, or we could pass the whole list
        // For simplicity in this grid view, we play just this item or add it to queue
        // But better UX is to play it as a track
        playerService.playQueue([item], 0);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => NowPlayingScreen(track: item),
          ),
        );
      } catch (e) {
        showPremiumToast(context, 'Error playing track: $e', isSuccess: false);
      }
    }
  }

  Widget _buildSkeletonLoading(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const SkeletonLoader(width: 150, height: 30),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Quick Access Grid Skeleton
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: 6,
              itemBuilder: (context, index) => const SkeletonLoader(width: double.infinity, height: 60),
            ),
            const SizedBox(height: 32),
            
            // Hero Skeleton
            const SkeletonLoader(width: 200, height: 24),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 3,
                itemBuilder: (context, index) => const Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonLoader(width: 160, height: 160),
                      SizedBox(height: 8),
                      SkeletonLoader(width: 120, height: 14),
                      SizedBox(height: 4),
                      SkeletonLoader(width: 80, height: 12),
                    ],
                  ),
                ),
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Section Skeleton
            const SkeletonLoader(width: 150, height: 24),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 4,
                itemBuilder: (context, index) => const Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonLoader(width: 130, height: 130),
                      SizedBox(height: 8),
                      SkeletonLoader(width: 100, height: 14),
                      SizedBox(height: 4),
                      SkeletonLoader(width: 60, height: 12),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, SpotifyProvider provider) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.signal_wifi_off, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            'No content available',
            style: TextStyle(color: Colors.white, fontSize: 18),
          ),
          const SizedBox(height: 8),
          const Text(
            'Check your internet connection',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => provider.loadHomeSections(),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }
}