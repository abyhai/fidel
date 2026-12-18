import 'package:flutter/material.dart';

/// A bounded, scrollable status for short landscape and large-text viewports.
class FidelStatusPanel extends StatelessWidget {
  const FidelStatusPanel(
      {super.key,
      required this.message,
      this.leading,
      this.action,
      this.loading = false});
  final String message;
  final Widget? leading, action;
  final bool loading;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight: box.hasBoundedHeight ? box.maxHeight : 0),
              child: Center(
                  child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            if (leading != null) ...[
                              leading!,
                              const SizedBox(height: 16)
                            ],
                            Semantics(
                                liveRegion: !loading,
                                child:
                                    Text(message, textAlign: TextAlign.center)),
                            if (loading) ...[
                              const SizedBox(height: 16),
                              SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                      semanticsLabel: message))
                            ],
                            if (action != null) ...[
                              const SizedBox(height: 16),
                              action!
                            ],
                          ])))))));
}
