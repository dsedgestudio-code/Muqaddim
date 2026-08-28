/// Thrown when an authenticated session is required but missing.
class NotAuthenticatedException extends StateError {
  NotAuthenticatedException() : super('Not authenticated');
  @override
  String get message => 'You must be logged in to perform this action.';
}

/// Thrown when attempting to modify a closed month.
class ClosedMonthException implements Exception {
  final int year;
  final int month;

  const ClosedMonthException({required this.year, required this.month});

  String get message => 'The month of $month/$year is closed and cannot be modified.';
}

/// Thrown when the user's role does not permit an action.
class UnauthorizedRoleException implements Exception {
  final String expectedRole;
  final String actualRole;

  const UnauthorizedRoleException({required this.expectedRole, required this.actualRole});

  String get message => 'Access denied. Requires $expectedRole, but you are $actualRole.';
}

/// Thrown when an action requires network access.
class OfflineException implements Exception {
  const OfflineException();
  
  String get message => 'You are currently offline. Please check your connection.';
}
