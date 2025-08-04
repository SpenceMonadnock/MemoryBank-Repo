import 'package:flutter/material.dart';

/// Specialized loading indicators for different app states
/// Provides contextual loading experiences with appropriate animations and messaging

/// Voice listening indicator with pulsing animation
class VoiceListeningIndicator extends StatefulWidget {
  final String? message;
  final Color? primaryColor;
  final Color? secondaryColor;
  final double size;
  final bool showWaveform;

  const VoiceListeningIndicator({
    super.key,
    this.message,
    this.primaryColor,
    this.secondaryColor,
    this.size = 80.0,
    this.showWaveform = true,
  });

  @override
  State<VoiceListeningIndicator> createState() => _VoiceListeningIndicatorState();
}

class _VoiceListeningIndicatorState extends State<VoiceListeningIndicator>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _waveController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _waveAnimation;

  @override
  void initState() {
    super.initState();
    
    // Pulse animation for the microphone
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Wave animation for voice waveform
    _waveController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _waveAnimation = Tween<double>(begin: 0.2, end: 1.0).animate(
      CurvedAnimation(parent: _waveController, curve: Curves.easeInOut),
    );

    _pulseController.repeat(reverse: true);
    _waveController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = widget.primaryColor ?? Theme.of(context).colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Animated microphone with pulse effect
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _pulseAnimation.value,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primaryColor.withOpacity(0.1),
                  border: Border.all(
                    color: primaryColor,
                    width: 2,
                  ),
                ),
                child: Icon(
                  Icons.mic,
                  size: widget.size * 0.4,
                  color: primaryColor,
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 16),

        // Voice waveform animation
        if (widget.showWaveform) ...[
          AnimatedBuilder(
            animation: _waveAnimation,
            builder: (context, child) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final delay = index * 0.2;
                  final animationValue = (_waveAnimation.value + delay) % 1.0;
                  final height = 4 + (animationValue * 20);
                  
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 3,
                    height: height,
                    decoration: BoxDecoration(
                      color: primaryColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              );
            },
          ),
          const SizedBox(height: 12),
        ],

        // Status message
        Text(
          widget.message ?? 'Listening...',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: primaryColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Database loading indicator with data flow animation
class DatabaseLoadingIndicator extends StatefulWidget {
  final String? message;
  final Color? primaryColor;
  final double size;
  final bool showDataFlow;

  const DatabaseLoadingIndicator({
    super.key,
    this.message,
    this.primaryColor,
    this.size = 60.0,
    this.showDataFlow = true,
  });

  @override
  State<DatabaseLoadingIndicator> createState() => _DatabaseLoadingIndicatorState();
}

class _DatabaseLoadingIndicatorState extends State<DatabaseLoadingIndicator>
    with TickerProviderStateMixin {
  late AnimationController _rotationController;
  late AnimationController _dataFlowController;
  late Animation<double> _rotationAnimation;
  late Animation<double> _dataFlowAnimation;

  @override
  void initState() {
    super.initState();
    
    _rotationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _rotationAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _rotationController, curve: Curves.linear),
    );

    _dataFlowController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _dataFlowAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _dataFlowController, curve: Curves.easeInOut),
    );

    _rotationController.repeat();
    _dataFlowController.repeat();
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _dataFlowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = widget.primaryColor ?? Theme.of(context).colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Animated database icon with rotation
        AnimatedBuilder(
          animation: _rotationAnimation,
          builder: (context, child) {
            return Transform.rotate(
              angle: _rotationAnimation.value * 2 * 3.14159,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primaryColor.withOpacity(0.1),
                ),
                child: Icon(
                  Icons.storage,
                  size: widget.size * 0.5,
                  color: primaryColor,
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 16),

        // Data flow animation
        if (widget.showDataFlow) ...[
          AnimatedBuilder(
            animation: _dataFlowAnimation,
            builder: (context, child) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildDataDot(_dataFlowAnimation.value, 0, primaryColor),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward, size: 12, color: primaryColor),
                  const SizedBox(width: 4),
                  _buildDataDot(_dataFlowAnimation.value, 0.3, primaryColor),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward, size: 12, color: primaryColor),
                  const SizedBox(width: 4),
                  _buildDataDot(_dataFlowAnimation.value, 0.6, primaryColor),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
        ],

        // Status message
        Text(
          widget.message ?? 'Accessing database...',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: primaryColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildDataDot(double animationValue, double delay, Color color) {
    final opacity = ((animationValue + delay) % 1.0);
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withOpacity(opacity),
      ),
    );
  }
}

/// Network syncing indicator with cloud sync animation
class NetworkSyncingIndicator extends StatefulWidget {
  final String? message;
  final Color? primaryColor;
  final double size;
  final bool showSyncArrows;
  final int? progress; // 0-100 percentage

  const NetworkSyncingIndicator({
    super.key,
    this.message,
    this.primaryColor,
    this.size = 60.0,
    this.showSyncArrows = true,
    this.progress,
  });

  @override
  State<NetworkSyncingIndicator> createState() => _NetworkSyncingIndicatorState();
}

class _NetworkSyncingIndicatorState extends State<NetworkSyncingIndicator>
    with TickerProviderStateMixin {
  late AnimationController _syncController;
  late AnimationController _cloudController;
  late Animation<double> _syncAnimation;
  late Animation<double> _cloudAnimation;

  @override
  void initState() {
    super.initState();
    
    _syncController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _syncAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _syncController, curve: Curves.easeInOut),
    );

    _cloudController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );
    _cloudAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _cloudController, curve: Curves.easeInOut),
    );

    _syncController.repeat();
    _cloudController.repeat();
  }

  @override
  void dispose() {
    _syncController.dispose();
    _cloudController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = widget.primaryColor ?? Theme.of(context).colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Animated cloud with sync arrows
        Stack(
          alignment: Alignment.center,
          children: [
            // Cloud icon with floating animation
            AnimatedBuilder(
              animation: _cloudAnimation,
              builder: (context, child) {
                final offset = ((_cloudAnimation.value * 2) - 1) * 5;
                return Transform.translate(
                  offset: Offset(0, offset),
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primaryColor.withOpacity(0.1),
                    ),
                    child: Icon(
                      Icons.cloud,
                      size: widget.size * 0.6,
                      color: primaryColor,
                    ),
                  ),
                );
              },
            ),

            // Sync arrows animation
            if (widget.showSyncArrows)
              AnimatedBuilder(
                animation: _syncAnimation,
                builder: (context, child) {
                  return Positioned(
                    bottom: -5,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.scale(
                          scale: 0.5 + (_syncAnimation.value * 0.5),
                          child: Icon(
                            Icons.arrow_upward,
                            size: 16,
                            color: primaryColor.withOpacity(_syncAnimation.value),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Transform.scale(
                          scale: 0.5 + ((1 - _syncAnimation.value) * 0.5),
                          child: Icon(
                            Icons.arrow_downward,
                            size: 16,
                            color: primaryColor.withOpacity(1 - _syncAnimation.value),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),

        const SizedBox(height: 16),

        // Progress bar if progress is provided
        if (widget.progress != null) ...[
          Container(
            width: 150,
            height: 4,
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(2),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (widget.progress! / 100).clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${widget.progress}%',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: primaryColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
        ],

        // Status message
        Text(
          widget.message ?? 'Syncing with cloud...',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: primaryColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Search loading indicator with magnifying glass animation
class SearchLoadingIndicator extends StatefulWidget {
  final String? message;
  final Color? primaryColor;
  final double size;
  final bool showSearchRings;

  const SearchLoadingIndicator({
    super.key,
    this.message,
    this.primaryColor,
    this.size = 60.0,
    this.showSearchRings = true,
  });

  @override
  State<SearchLoadingIndicator> createState() => _SearchLoadingIndicatorState();
}

class _SearchLoadingIndicatorState extends State<SearchLoadingIndicator>
    with TickerProviderStateMixin {
  late AnimationController _searchController;
  late AnimationController _ringsController;
  late Animation<double> _searchAnimation;
  late Animation<double> _ringsAnimation;

  @override
  void initState() {
    super.initState();
    
    _searchController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _searchAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _searchController, curve: Curves.easeInOut),
    );

    _ringsController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );
    _ringsAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _ringsController, curve: Curves.easeOut),
    );

    _searchController.repeat();
    _ringsController.repeat();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _ringsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = widget.primaryColor ?? Theme.of(context).colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Animated search icon with expanding rings
        Stack(
          alignment: Alignment.center,
          children: [
            // Expanding rings animation
            if (widget.showSearchRings)
              AnimatedBuilder(
                animation: _ringsAnimation,
                builder: (context, child) {
                  return Stack(
                    alignment: Alignment.center,
                    children: List.generate(3, (index) {
                      final delay = index * 0.3;
                      final animationValue = (_ringsAnimation.value + delay) % 1.0;
                      final scale = 0.5 + (animationValue * 1.5);
                      final opacity = 1.0 - animationValue;
                      
                      return Transform.scale(
                        scale: scale,
                        child: Container(
                          width: widget.size,
                          height: widget.size,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: primaryColor.withOpacity(opacity * 0.3),
                              width: 2,
                            ),
                          ),
                        ),
                      );
                    }),
                  );
                },
              ),

            // Search icon with rotation
            AnimatedBuilder(
              animation: _searchAnimation,
              builder: (context, child) {
                return Transform.rotate(
                  angle: _searchAnimation.value * 0.5,
                  child: Container(
                    width: widget.size * 0.6,
                    height: widget.size * 0.6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primaryColor.withOpacity(0.1),
                    ),
                    child: Icon(
                      Icons.search,
                      size: widget.size * 0.3,
                      color: primaryColor,
                    ),
                  ),
                );
              },
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Animated dots
        AnimatedBuilder(
          animation: _searchAnimation,
          builder: (context, child) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (index) {
                final delay = index * 0.3;
                final animationValue = (_searchAnimation.value + delay) % 1.0;
                final opacity = (animationValue > 0.5) ? 1.0 : 0.3;
                
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primaryColor.withOpacity(opacity),
                  ),
                );
              }),
            );
          },
        ),

        const SizedBox(height: 12),

        // Status message
        Text(
          widget.message ?? 'Searching memories...',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: primaryColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Generic loading state wrapper with fade transitions
class LoadingStateWrapper extends StatefulWidget {
  final Widget child;
  final bool isLoading;
  final Widget loadingIndicator;
  final Duration transitionDuration;

  const LoadingStateWrapper({
    super.key,
    required this.child,
    required this.isLoading,
    required this.loadingIndicator,
    this.transitionDuration = const Duration(milliseconds: 300),
  });

  @override
  State<LoadingStateWrapper> createState() => _LoadingStateWrapperState();
}

class _LoadingStateWrapperState extends State<LoadingStateWrapper>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.transitionDuration,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    if (widget.isLoading) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(LoadingStateWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoading != oldWidget.isLoading) {
      if (widget.isLoading) {
        _controller.forward();
      } else {
        _controller.reverse();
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
    return Stack(
      children: [
        widget.child,
        if (widget.isLoading)
          AnimatedBuilder(
            animation: _fadeAnimation,
            builder: (context, child) {
              return Opacity(
                opacity: _fadeAnimation.value,
                child: Container(
                  color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.8),
                  child: Center(
                    child: widget.loadingIndicator,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}