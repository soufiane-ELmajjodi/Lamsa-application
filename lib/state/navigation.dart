import 'package:flutter/material.dart';

/// Root navigator key: lets the auth gate unwind pushed routes when the
/// session expires or ends, so no authenticated page stays on top of the
/// sign-in screen.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
