import 'package:flutter/widgets.dart';

/// Puts the keyboard away for good, before a menu or dialog opens. Otherwise
/// it comes back once that's closed, over the form it's in, as the text field
/// typed in before still has the focus there.
void closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();
