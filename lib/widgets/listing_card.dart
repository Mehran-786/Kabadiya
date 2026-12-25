import 'package:flutter/material.dart';
import '../models/listing.dart';
import '../services/photo_service.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'kb_widgets.dart';

// One listing in a list (used by seller, collector and admin screens).
class ListingCard extends StatelessWidget {
  final Listing listing;
  final VoidCallback onTap;
  final String? extra; // e.g. "3 bids" or "Your bid: Rs 40/kg"
  final bool showSeller;
  const ListingCard({super.key, required this.listing, required this.onTap, this.extra, this.showSeller = false});

  @override
  Widget build(BuildContext context) {
    final first = listing.items.isNotEmpty ? listing.items.first.material : 'paper';
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (listing.photos.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.network(
                    PhotoService.urlOf(listing.photos.first.path),
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => MaterialAvatar(first, size: 72),
                  ),
                )
              else
                MaterialAvatar(first, size: 72),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            listing.materialsText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5, letterSpacing: -0.2),
                          ),
                        ),
                        StatusChip(listing.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      listing.items.map((i) => '${kg(i.estMinKg)}-${kg(i.estMaxKg)}').join('  |  '),
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.place_outlined, size: 14, color: AppColors.muted),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            listing.place.isEmpty ? 'Location pinned' : listing.place,
                            style: TextStyle(color: AppColors.muted, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (showSeller && listing.sellerName.isNotEmpty)
                      Text('Seller: ${listing.sellerName}', style: const TextStyle(fontSize: 13)),
                    if (listing.status == 'open')
                      Text(timeLeft(listing.biddingClosesAt),
                          style: TextStyle(color: AppColors.accent600, fontSize: 13, fontWeight: FontWeight.w600)),
                    if (listing.totalAmount != null)
                      Text(money(listing.totalAmount), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.green700)),
                    if (extra != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(extra!, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.blue)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
