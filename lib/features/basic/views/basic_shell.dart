import 'package:flutter/material.dart';

import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/bottom_bar.dart';
import 'basic_home_screen.dart';
import 'basic_library_screen.dart';

/// Basic Mode: its Home and its own Library (Basic creations only),
/// switched by a small floating nav pill. Nothing here is shared with Pro
/// Mode's pages or library.
class BasicShell extends StatefulWidget {
  const BasicShell({super.key});

  @override
  State<BasicShell> createState() => _BasicShellState();
}

class _BasicShellState extends State<BasicShell> {
  BasicTab _tab = BasicTab.home;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final navBottom = 18 + safeBottom;
    // Content keeps clear of the pill.
    const clear = BasicNavPill.height + 24;
    return ColoredBox(
      color: AppColors.background,
      child: Stack(
        children: [
          Positioned.fill(
            // Only the open page is built. Not an IndexedStack: on some
            // Android GPUs (Impeller/Vulkan, seen on OPPO) Home turned fully
            // black once scrolled when it sat inside one.
            child: _tab == BasicTab.home
                ? const BasicHomeScreen(bottomInset: clear)
                : const BasicLibraryScreen(bottomInset: clear),
          ),
          // Fade to black behind the pill, as in Pro.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 110 + safeBottom,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Colors.black],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: navBottom,
            child: Center(
              child: BasicNavPill(
                tab: _tab,
                onChanged: (t) => setState(() => _tab = t),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
