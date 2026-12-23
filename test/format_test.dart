import 'package:flutter_test/flutter_test.dart';
import 'package:kabadiaapp/models/bid.dart';
import 'package:kabadiaapp/models/listing.dart';
import 'package:kabadiaapp/services/material_service.dart';
import 'package:kabadiaapp/utils/format.dart';
import 'package:kabadiaapp/utils/validators.dart';

void main() {
  test('new material names become safe keys, Other items show the seller words', () {
    expect(MaterialService.keyFromName('Old TV set'), 'old_tv_set');
    expect(MaterialService.keyFromName('  LCD / LED  '), 'lcd_led');
    expect(MaterialService.keyFromName('!!'), '');
    expect(itemTitle('other', 'ceiling fan'), 'Other: ceiling fan');
    expect(itemTitle('paper', 'newspapers'), 'Paper');
    expect(materialKeys.last, 'other');
    expect(Validators.rate('45'), isNull);
    expect(Validators.rate('0'), isNotNull);
    expect(Validators.rate('abc'), isNotNull);
  });

  test('money() adds commas and handles decimals and negatives', () {
    expect(money(1400), 'Rs 1,400');
    expect(money(1234567.5), 'Rs 1,234,567.50');
    expect(money(-250), '-Rs 250');
    expect(money(null), 'Rs 0');
  });

  test('kg() and names', () {
    expect(kg(10), '10 kg');
    expect(kg(2.5), '2.50 kg');
    expect(materialName('ewaste'), 'E-waste');
    expect(statusName('on_the_way'), 'Collector on the way');
  });

  test('Listing.fromMap reads items, photos and bid count', () {
    final l = Listing.fromMap({
      'id': 'l1',
      'seller_id': 's1',
      'status': 'open',
      'area': 'Saddar',
      'city': 'Wah',
      'approx_lat': 33.75,
      'approx_lng': 72.75,
      'bidding_closes_at': '2030-01-01T10:00:00Z',
      'listing_items': [
        {'material': 'paper', 'label': 'news', 'est_min_kg': 8, 'est_max_kg': 12},
        {'material': 'iron', 'label': '', 'est_min_kg': 2, 'est_max_kg': 4},
      ],
      'listing_photos': [
        {'id': 1, 'path': 'u/l1/a.jpg', 'angle': 'top'}
      ],
      'bids': [
        {'count': 3}
      ],
    });
    expect(l.items.length, 2);
    expect(l.photos.single.angle, 'top');
    expect(l.bidCount, 3);
    expect(l.place, 'Saddar, Wah');
    expect(l.estimatedKgMiddle, 13);
  });

  test('estimated total of a bid = rate x middle weight', () {
    final listing = Listing.fromMap({
      'id': 'l1',
      'seller_id': 's1',
      'status': 'open',
      'approx_lat': 1,
      'approx_lng': 1,
      'bidding_closes_at': '2030-01-01T10:00:00Z',
      'listing_items': [
        {'material': 'paper', 'est_min_kg': 8, 'est_max_kg': 12},
      ],
    });
    final bid = Bid.fromMap({
      'id': 'b1',
      'listing_id': 'l1',
      'collector_id': 'c1',
      'status': 'pending',
      'bid_items': [
        {'material': 'paper', 'rate_per_kg': 40},
      ],
    });
    // 40 Rs x 10 kg
    expect(bidTotal(bid, listing), 400);
  });
}

double bidTotal(Bid bid, Listing listing) {
  double sum = 0;
  for (final i in listing.items) {
    sum += bid.rateFor(i.material) * i.middleKg;
  }
  return sum;
}
