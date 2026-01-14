import 'package:flutter/material.dart';

class PulseScreen extends StatefulWidget {
  const PulseScreen({super.key});

  @override
  State<PulseScreen> createState() => _PulseScreenState();
}

class _PulseScreenState extends State<PulseScreen> {
  bool _isPulseMode = true;

  @override
  Widget build(BuildContext context) {
    final pulses = <_PulseItem>[
      _PulseItem(
        location: 'Downtown Toronto - 3 min ago',
        headline: 'Road closure on King St.',
        description: 'Two-lane closure reported near King & Bay. Expect delays.',
        source: 'City Feed',
      ),
      _PulseItem(
        location: 'Harbourfront - 5 min ago',
        headline: 'Fog advisory lifted',
        description: 'Visibility improving; ferry schedule returning to normal.',
        source: 'Weather Desk',
      ),
      _PulseItem(
        location: 'Midtown - 8 min ago',
        headline: 'Minor collision cleared',
        description: 'All lanes open on Eglinton after brief incident.',
        source: 'Community Alert',
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              scrollDirection: Axis.vertical,
              itemCount: pulses.length,
              itemBuilder: (context, index) {
                final item = pulses[index];
                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            item.location,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '${index + 1}/${pulses.length}',
                            style: const TextStyle(
                              color: Colors.white38,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        item.headline,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        item.description,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white10,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text(
                          item.source,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Swipe up for next update',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 8),
                          Icon(
                            Icons.keyboard_arrow_up,
                            color: Colors.white54,
                            size: 28,
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            Positioned(
              left: 16,
              top: MediaQuery.of(context).size.height * 0.35,
              child: GestureDetector(
                onTap: () {
                  setState(() => _isPulseMode = false);
                  final navigator = Navigator.of(context);
                  Future.delayed(const Duration(milliseconds: 180), () {
                    navigator.pop();
                  });
                },
                child: Container(
                  width: 56,
                  height: 150,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      alignment: _isPulseMode
                          ? Alignment.topCenter
                          : Alignment.bottomCenter,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.blue,
                        ),
                        child: Icon(
                          _isPulseMode ? Icons.play_arrow : Icons.map,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PulseItem {
  final String location;
  final String headline;
  final String description;
  final String source;

  _PulseItem({
    required this.location,
    required this.headline,
    required this.description,
    required this.source,
  });
}
