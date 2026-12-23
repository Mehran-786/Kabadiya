import 'package:flutter/material.dart';
import '../models/listing.dart';
import '../services/photo_service.dart';
import '../theme/app_theme.dart';

// Row of thumbnails; tap one to see it large and swipe through the others.
class PhotoGallery extends StatelessWidget {
  final List<ListingPhoto> photos;
  final void Function(ListingPhoto photo)? onDelete; // only given to the seller
  const PhotoGallery({super.key, required this.photos, this.onDelete});

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return Text('No photos added.', style: TextStyle(color: AppColors.muted));
    }
    return SizedBox(
      height: 110,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        itemBuilder: (context, index) {
          final p = photos[index];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Stack(
              children: [
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => PhotoViewerScreen(photos: photos, startIndex: index)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      PhotoService.urlOf(p.path),
                      width: 110,
                      height: 110,
                      fit: BoxFit.cover,
                      errorBuilder: (c, e, s) => Container(
                        width: 110,
                        height: 110,
                        color: AppColors.border,
                        child: const Icon(Icons.broken_image),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                    child: Text(p.angle, style: const TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                ),
                if (onDelete != null)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: InkWell(
                      onTap: () => onDelete!(p),
                      child: Container(
                        decoration: BoxDecoration(color: AppColors.red, shape: BoxShape.circle),
                        padding: const EdgeInsets.all(3),
                        child: const Icon(Icons.close, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class PhotoViewerScreen extends StatelessWidget {
  final List<ListingPhoto> photos;
  final int startIndex;
  const PhotoViewerScreen({super.key, required this.photos, required this.startIndex});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, title: const Text('Photos')),
      body: PageView.builder(
        controller: PageController(initialPage: startIndex),
        itemCount: photos.length,
        itemBuilder: (context, i) => InteractiveViewer(
          child: Center(child: Image.network(PhotoService.urlOf(photos[i].path), fit: BoxFit.contain)),
        ),
      ),
    );
  }
}
