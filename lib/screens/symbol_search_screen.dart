import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';

/// Searches for and picks a symbol to add to the watchlist. Pops with the
/// selected symbol as the result.
class SymbolSearchScreen extends StatefulWidget {
  const SymbolSearchScreen({super.key, required this.symbols});

  /// Selectable symbols (sorted). When empty, a symbol can still be typed in.
  final List<String> symbols;

  @override
  State<SymbolSearchScreen> createState() => _SymbolSearchScreenState();
}

class _SymbolSearchScreenState extends State<SymbolSearchScreen> {
  static const int _maxResults = 100;

  String _query = '';

  List<String> get _matches {
    final q = _query.trim().toUpperCase();
    final out = <String>[];
    for (final s in widget.symbols) {
      if (q.isEmpty || s.contains(q)) {
        out.add(s);
        if (out.length >= _maxResults) {
          break;
        }
      }
    }
    return out;
  }

  void _submit(String value) {
    final symbol = value.trim().toUpperCase();
    if (symbol.isNotEmpty) {
      Navigator.of(context).pop(symbol);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final matches = _matches;
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('symbol-search-field'),
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: strings.searchHint,
            border: InputBorder.none,
          ),
          onChanged: (value) => setState(() => _query = value),
          onSubmitted: _submit,
        ),
      ),
      body: matches.isEmpty
          ? Center(child: Text(strings.searchNoMatch))
          : ListView.builder(
              itemCount: matches.length,
              itemBuilder: (context, index) {
                final symbol = matches[index];
                return ListTile(
                  title: Text(symbol),
                  onTap: () => Navigator.of(context).pop(symbol),
                );
              },
            ),
    );
  }
}
