import 'game.dart';

final class MirrorTouch {
  final Map<int, CellAddress?> _contacts = {};
  bool _paired = false;

  bool holds(CellAddress cell) => !_paired && _contacts.containsValue(cell);

  CellPair? down(int pointer, CellAddress cell) {
    if (_contacts.containsKey(pointer)) return null;
    _contacts[pointer] = cell;
    if (_paired || _contacts.length != 2) return null;
    _paired = true;
    final first = _contacts.values.first;
    if (first == null || first.group == cell.group) return null;
    return (first, cell);
  }

  bool leave(int pointer) {
    if (_contacts[pointer] == null) return false;
    _contacts[pointer] = null;
    return true;
  }

  bool release(int pointer) {
    final wasHeld = _contacts.remove(pointer) != null;
    if (_contacts.isEmpty) _paired = false;
    return wasHeld;
  }

  void clear() {
    _contacts.clear();
    _paired = false;
  }
}
