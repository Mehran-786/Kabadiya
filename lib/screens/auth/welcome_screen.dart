import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';

// One tutorial slide.
class _Slide {
  final String image; // file in assets/images
  final String chip; // the highlighted step in the chip row
  final String title;
  final String text;
  final Color card; // colour behind the picture
  const _Slide(this.image, this.chip, this.title, this.text, this.card);
}

// Tutorial with three slides (dark style with a big picture card on top).
//  - role null: shown the first time the app is opened (what Kabadiya is).
//  - role set : shown after a user signs in for the first time (how to use the app for that role).
// It can be opened again from the drawer ("App tutorial").
class WelcomeScreen extends StatefulWidget {
  final VoidCallback onDone;
  final String? role; // household | business | collector | null
  const WelcomeScreen({super.key, required this.onDone, this.role});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  static const _mint = Color(0xFFE9F9C8);
  static const _green = Color(0xFFD6F49E);
  static const _lime = Color(0xFFF1FBDD);

  List<_Slide> get _slides {
    if (widget.role == 'collector') {
      return const [
        _Slide('mat-ewaste.webp', 'Browse', 'Find scrap\nnear you',
            'Open Browse to see listings around you and send a sealed bid. Sellers never see other bids.', _mint),
        _Slide('scene-phone.webp', 'Top up', 'Top up your\nwallet first',
            'Sellers are paid from your wallet. Tap the round Top up button and send the payment screenshot.', _green),
        _Slide('collector-verified.webp', 'Pickup', 'Weigh, pay,\nget rated',
            'Mark on the way and arrived, enter the real weights, and the seller approves the payment.', _lime),
      ];
    }
    if (widget.role == 'household' || widget.role == 'business') {
      return const [
        _Slide('scene-phone.webp', 'Sell', 'Tap Sell to\nlist your scrap',
            'Use the round Sell button at the bottom. Add materials, photos and a map pin.', _mint),
        _Slide('mat-copper.webp', 'Bids', 'Pick the\nbest bid',
            'Bids arrive live. Open your listing, compare the offers and accept the one you like.', _green),
        _Slide('collector-verified.webp', 'Get paid', 'Check the weight,\nget paid',
            'The collector weighs at your door. Approve it and the money lands in your wallet.', _lime),
      ];
    }
    return const [
      _Slide('scene-phone.webp', 'List', 'Turn your scrap\ninto cash',
          'List paper, plastic, metal or e-waste in a minute, right from your phone.', _mint),
      _Slide('mat-copper.webp', 'Bid', 'Collectors send\nsealed bids',
          'Verified kabadiwalas compete for your scrap. You choose the best rate.', _green),
      _Slide('collector-verified.webp', 'Paid', 'Weighed at your door,\npaid to your wallet',
          'Every kilo is weighed in front of you and every payment is recorded.', _lime),
    ];
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_page == _slides.length - 1) {
      widget.onDone();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
  }

  void _jump(int i) {
    _controller.animateToPage(i, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides;
    final last = _page == slides.length - 1;
    final size = MediaQuery.sizeOf(context);
    // picture card: about half of the screen, never too tall on big phones or too small on small ones
    final cardHeight = (size.height * 0.46).clamp(260.0, 460.0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  // progress segments
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                    child: Row(
                      children: [
                        for (int i = 0; i < slides.length; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              height: 4,
                              decoration: BoxDecoration(
                                color: i <= _page ? Colors.white : Colors.white24,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: slides.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (context, i) => _slideView(slides[i], cardHeight),
                    ),
                  ),
                  // step chips: the current one is mint, the others dark
                  SizedBox(
                    height: 46,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (int i = 0; i < slides.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: GestureDetector(
                              onTap: () => _jump(i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                padding: EdgeInsets.symmetric(horizontal: i == _page ? 26 : 18, vertical: 11),
                                decoration: BoxDecoration(
                                  color: i == _page ? AppColors.lime : AppColors.ink2,
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Text(
                                  slides[i].chip,
                                  style: TextStyle(
                                    color: i == _page ? AppColors.onLime : Colors.white70,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                    child: Row(
                      children: [
                        TextButton(
                          onPressed: widget.onDone,
                          style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(72, 54)),
                          child: const Text('Skip', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.onLime,
                              minimumSize: const Size(64, 58),
                            ),
                            onPressed: _next,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(last ? 'Get started' : 'Next'),
                                const SizedBox(width: 6),
                                const Icon(Icons.chevron_right_rounded, size: 22),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _slideView(_Slide s, double cardHeight) {
    return LayoutBuilder(builder: (context, box) {
      // on short screens the picture shrinks so the text always fits
      final h = (box.maxHeight - 180).clamp(160.0, cardHeight);
      return SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            Container(
              height: h,
              width: double.infinity,
              decoration: BoxDecoration(color: s.card, borderRadius: BorderRadius.circular(32)),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // soft circle behind the picture, like the reference illustration
                  Container(
                    width: h * 0.78,
                    height: h * 0.78,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.55)),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(h),
                    child: Image.asset('assets/images/${s.image}', width: h * 0.62, height: h * 0.62, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 18,
                    left: 18,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset('assets/images/logo-mark.png', width: 34, height: 34),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(
              s.title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 28, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                s.text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 15, height: 1.4),
              ),
            ),
          ],
        ),
      );
    });
  }
}
