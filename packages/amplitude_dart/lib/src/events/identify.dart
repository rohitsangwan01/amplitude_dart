import '../logger.dart';
import '../utilities/json_util.dart';

/// User property operations supported by Amplitude.
enum IdentifyOperation {
  set(r'$set'),
  setOnce(r'$setOnce'),
  add(r'$add'),
  append(r'$append'),
  clearAll(r'$clearAll'),
  prepend(r'$prepend'),
  unset(r'$unset'),
  preInsert(r'$preInsert'),
  postInsert(r'$postInsert'),
  remove(r'$remove');

  const IdentifyOperation(this.operationType);
  final String operationType;
}

/// Builder for user (or group) property operations.
///
/// Each property may only be used once per [Identify]. A [clearAll] wipes
/// every previous operation and blocks any later one.
///
/// ```dart
/// amplitude.identify(Identify()
///   ..set('plan', 'pro')
///   ..add('logins', 1)
///   ..append('tags', ['a', 'b']));
/// ```
class Identify {
  /// The value Amplitude uses for operations that carry no value (`$unset`, `$clearAll`).
  static const String unsetValue = '-';

  final Set<String> _propertySet = {};
  final Map<String, Object?> _properties = {};

  /// A deep copy of the operations built so far.
  Map<String, Object?> get properties => deepCopyMap(_properties);

  Identify set(String property, Object value) => _setUserProperty(IdentifyOperation.set, property, value);
  Identify setOnce(String property, Object value) => _setUserProperty(IdentifyOperation.setOnce, property, value);
  Identify add(String property, num value) => _setUserProperty(IdentifyOperation.add, property, value);
  Identify append(String property, Object value) => _setUserProperty(IdentifyOperation.append, property, value);
  Identify prepend(String property, Object value) => _setUserProperty(IdentifyOperation.prepend, property, value);
  Identify preInsert(String property, Object value) =>
      _setUserProperty(IdentifyOperation.preInsert, property, value);
  Identify postInsert(String property, Object value) =>
      _setUserProperty(IdentifyOperation.postInsert, property, value);
  Identify remove(String property, Object value) => _setUserProperty(IdentifyOperation.remove, property, value);
  Identify unset(String property) => _setUserProperty(IdentifyOperation.unset, property, unsetValue);

  /// Removes all user properties. Ignores every other operation on this object.
  Identify clearAll() {
    _properties
      ..clear()
      ..[IdentifyOperation.clearAll.operationType] = unsetValue;
    return this;
  }

  Identify _setUserProperty(IdentifyOperation operation, String property, Object? value) {
    final logger = ConsoleLogger.shared;
    if (property.isEmpty) {
      logger.warn('Attempting to perform operation ${operation.operationType} with an empty property, ignoring');
      return this;
    }
    if (value == null) {
      logger.warn(
          'Attempting to perform operation ${operation.operationType} with null value for property $property, ignoring');
      return this;
    }
    if (_properties.containsKey(IdentifyOperation.clearAll.operationType)) {
      logger.warn(r'This Identify already contains a $clearAll operation, ignoring operation');
      return this;
    }
    if (_propertySet.contains(property)) {
      logger.warn('Already used property $property in previous operation, ignoring operation ${operation.operationType}');
      return this;
    }
    final ops = _properties.putIfAbsent(operation.operationType, () => <String, Object?>{}) as Map<String, Object?>;
    ops[property] = value;
    _propertySet.add(property);
    return this;
  }
}
